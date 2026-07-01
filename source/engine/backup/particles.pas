unit Particles;

interface

uses
  SysUtils, Math, raylib, raymath, r3d;

const
  MAX_PARTICLES = 4096;
  DEG2RAD = PI / 180.0;
  IMPACT_DURATION = 1.5;
  GRAVITY = 9.81;

type
  TParticle = record
    pos: TVector3;
    vel: TVector3;
    life: Single;
    size: Single;
    rotation: Single;
  end;

  { TLaserImpact - класс для эффекта попадания лазера }
  TLaserImpact = class
  private
    FParticles: array[0..MAX_PARTICLES-1] of TParticle;
    FParticleCount: Integer;
    FActive: Boolean;
    FTime: Single;
    FImpactPos: TVector3;

    // Данные для инстансинга
    FPositions: array[0..MAX_PARTICLES-1] of TVector3;
    FRotations: array[0..MAX_PARTICLES-1] of TQuaternion;
    FScales: array[0..MAX_PARTICLES-1] of TVector3;

    // R3D ресурсы
    FMesh: TR3D_Mesh;
    FMaterial: TR3D_Material;
    FInstances: TR3D_InstanceBuffer;
    FTexture: TTexture;
    FUseDefaultTexture: Boolean;
    FMeshLoaded: Boolean;
    FMaterialLoaded: Boolean;
    FInstancesLoaded: Boolean;

    // Настройки
    FHasGravity: Boolean;
    FSpeedMultiplier: Single;
    FSizeMultiplier: Single;
    FBrightness: Single;
    FUseFullSphere: Boolean;
    FParticleColor: TColorB;

    // Приватные методы
    function QuaternionFromAngleY(angle: Single): TQuaternion;
    procedure UpdateParticles(dt: Single);
    procedure UploadToGPU;
    procedure ClearInstances;
    procedure InitResources(startSize: Single);
    procedure CleanupResources;

  public
    // Конструктор/деструктор
    constructor Create(startSize: Single = 0.25; hasGravity: Boolean = True);
   // constructor CreateFromFile(const texturePath: String; startSize: Single = 0.25; hasGravity: Boolean = True);
    destructor Destroy; override;

    // Основные методы
    procedure Spawn(const position: TVector3; particleCount: Integer = 200);
    procedure SpawnWithNormal(const position, normal: TVector3; particleCount: Integer = 200);
    procedure Update(dt: Single);
    procedure Draw;

    // Свойства
    property Active: Boolean read FActive;
    property ParticleCount: Integer read FParticleCount;
    property ImpactPos: TVector3 read FImpactPos;

    // Настройки эффекта
    property HasGravity: Boolean read FHasGravity write FHasGravity;
    property SpeedMultiplier: Single read FSpeedMultiplier write FSpeedMultiplier;
    property SizeMultiplier: Single read FSizeMultiplier write FSizeMultiplier;
    property Brightness: Single read FBrightness write FBrightness;
    property UseFullSphere: Boolean read FUseFullSphere write FUseFullSphere;
    property ParticleColor: TColorB read FParticleColor write FParticleColor;
  end;

implementation

{ TLaserImpact }

procedure TLaserImpact.InitResources(startSize: Single);
var
  image: TImage;
begin
  // Создаем текстуру с мягким свечением (градиент от центра)
  image := GenImageGradientRadial(64, 64, 0.0, WHITE, BLACK);
  FTexture := LoadTextureFromImage(image);
  UnloadImage(image);
  FUseDefaultTexture := True;

  // Создаем квадратный меш для частиц
  FillChar(FMesh, SizeOf(TR3D_Mesh), 0);
  FMesh := R3D_GenMeshQuad(startSize, startSize, 1, 1, Vector3Create(0, 0, 1));
  FMesh.shadowCastMode := R3D_SHADOW_CAST_DISABLED;
  FMeshLoaded := True;

  // Настройка материала
  FillChar(FMaterial, SizeOf(TR3D_Material), 0);
  FMaterial := R3D_GetDefaultMaterial();
  FMaterial.billboardMode := R3D_BILLBOARD_FRONT;
  FMaterial.blendMode := R3D_BLEND_ADDITIVE;
  FMaterial.albedo.texture := R3D_GetBlackTexture();
  FMaterial.emission.texture := FTexture;
  FMaterial.emission.energy := FBrightness;
  FMaterial.emission.color := FParticleColor;
  FMaterialLoaded := True;

  // Создаем буфер инстансов
  FillChar(FInstances, SizeOf(TR3D_InstanceBuffer), 0);
  FInstances := R3D_LoadInstanceBuffer(MAX_PARTICLES,
    R3D_INSTANCE_POSITION or R3D_INSTANCE_ROTATION or R3D_INSTANCE_SCALE);
  FInstancesLoaded := True;
end;

procedure TLaserImpact.CleanupResources;
begin
  if FInstancesLoaded then
  begin
    R3D_UnloadInstanceBuffer(FInstances);
    FillChar(FInstances, SizeOf(TR3D_InstanceBuffer), 0);
    FInstancesLoaded := False;
  end;

  if FMaterialLoaded then
  begin
    R3D_UnloadMaterial(FMaterial);
    FillChar(FMaterial, SizeOf(TR3D_Material), 0);
    FMaterialLoaded := False;
  end;

  if FMeshLoaded then
  begin
    R3D_UnloadMesh(FMesh);
    FillChar(FMesh, SizeOf(TR3D_Mesh), 0);
    FMeshLoaded := False;
  end;

  if FUseDefaultTexture and (FTexture.id <> 0) then
  begin
    UnloadTexture(FTexture);
    FTexture.id := 0;
  end;
end;

constructor TLaserImpact.Create(startSize: Single; hasGravity: Boolean);
var
  i: Integer;
begin
  inherited Create;

  // Инициализация настроек
  FHasGravity := hasGravity;
  FSpeedMultiplier := 1.0;
  FSizeMultiplier := 1.0;
  FBrightness := 10.0;
  FUseFullSphere := not hasGravity;
  FParticleColor := ColorCreate(255, 100, 100, 255);

  // Флаги загрузки ресурсов
  FMeshLoaded := False;
  FMaterialLoaded := False;
  FInstancesLoaded := False;
  FUseDefaultTexture := False;
  FTexture.id := 0;

  FParticleCount := 0;
  FActive := False;
  FTime := 0;

  // Инициализация массивов
  for i := 0 to MAX_PARTICLES - 1 do
  begin
    FParticles[i].pos := Vector3Create(0, 0, 0);
    FParticles[i].vel := Vector3Create(0, 0, 0);
    FParticles[i].life := 0;
    FParticles[i].size := 0;
    FParticles[i].rotation := 0;

    FPositions[i] := Vector3Create(0, 0, 0);
    FRotations[i] := QuaternionFromAngleY(0);
    FScales[i] := Vector3Create(0, 0, 0);
  end;

  // Инициализация ресурсов
  InitResources(startSize);
end;

{constructor TLaserImpact.CreateFromFile(const texturePath: String;
  startSize: Single; hasGravity: Boolean);
var
  i: Integer;
begin
  inherited Create;

  // Инициализация настроек
  FHasGravity := hasGravity;
  FSpeedMultiplier := 1.0;
  FSizeMultiplier := 1.0;
  FBrightness := 3.0;
  FUseFullSphere := not hasGravity;
  FParticleColor := ColorCreate(255, 100, 100, 255);

  // Флаги загрузки ресурсов
  FMeshLoaded := False;
  FMaterialLoaded := False;
  FInstancesLoaded := False;
  FUseDefaultTexture := False;
  FTexture.id := 0;

  FParticleCount := 0;
  FActive := False;
  FTime := 0;

  // Инициализация массивов
  for i := 0 to MAX_PARTICLES - 1 do
  begin
    FParticles[i].pos := Vector3Create(0, 0, 0);
    FParticles[i].vel := Vector3Create(0, 0, 0);
    FParticles[i].life := 0;
    FParticles[i].size := 0;
    FParticles[i].rotation := 0;

    FPositions[i] := Vector3Create(0, 0, 0);
    FRotations[i] := QuaternionFromAngleY(0);
    FScales[i] := Vector3Create(0, 0, 0);
  end;

  // Создаем меш
  FillChar(FMesh, SizeOf(TR3D_Mesh), 0);
  FMesh := R3D_GenMeshQuad(startSize, startSize, 1, 1, Vector3Create(0, 0, 1));
  FMesh.shadowCastMode := R3D_SHADOW_CAST_DISABLED;
  FMeshLoaded := True;

  // Загружаем материал из файла
  FillChar(FMaterial, SizeOf(TR3D_Material), 0);
  FMaterial := R3D_GetDefaultMaterial();
  FMaterial.billboardMode := R3D_BILLBOARD_FRONT;
  FMaterial.blendMode := R3D_BLEND_ADDITIVE;
  FMaterial.albedo := R3D_LoadAlbedoMap(PAnsiChar(texturePath), WHITE);
  FMaterial.emission := R3D_LoadEmissionMap(PAnsiChar(texturePath), FParticleColor, FBrightness);
  FMaterialLoaded := True;

  // Создаем буфер инстансов
  FillChar(FInstances, SizeOf(TR3D_InstanceBuffer), 0);
  FInstances := R3D_LoadInstanceBuffer(MAX_PARTICLES,
    R3D_INSTANCE_POSITION or R3D_INSTANCE_ROTATION or R3D_INSTANCE_SCALE);
  FInstancesLoaded := True;
end; }

destructor TLaserImpact.Destroy;
begin
  CleanupResources;
  inherited;
end;

function TLaserImpact.QuaternionFromAngleY(angle: Single): TQuaternion;
var
  halfAngle: Single;
begin
  halfAngle := angle * 0.5;
  Result.x := 0;
  Result.y := Sin(halfAngle);
  Result.z := 0;
  Result.w := Cos(halfAngle);
end;

procedure TLaserImpact.ClearInstances;
var
  i: Integer;
  zeroPos: TVector3;
  zeroRot: TQuaternion;
  zeroScale: TVector3;
begin
  if not FInstancesLoaded then
    Exit;

  zeroPos := Vector3Zero;
  //zeroRot := QuaternionFromAngleY(0);
  zeroRot := QuaternionIdentity();  // нулевое вращение (единичный кватернион)
  zeroScale := Vector3Zero;

  for i := 0 to MAX_PARTICLES - 1 do
  begin
    FPositions[i] := zeroPos;
    FRotations[i] := zeroRot;
    FScales[i] := zeroScale;
  end;

  R3D_UploadInstances(FInstances, R3D_INSTANCE_POSITION, 0, MAX_PARTICLES, @FPositions[0], True);
  R3D_UploadInstances(FInstances, R3D_INSTANCE_ROTATION, 0, MAX_PARTICLES, @FRotations[0], True);
  R3D_UploadInstances(FInstances, R3D_INSTANCE_SCALE, 0, MAX_PARTICLES, @FScales[0], True);
end;

procedure TLaserImpact.Spawn(const position: TVector3; particleCount: Integer);
var
  i: Integer;
  angle, azimuth, speed: Single;
begin
  if particleCount > MAX_PARTICLES then
    particleCount := MAX_PARTICLES;

  // Создаем новые частицы
  for i := 0 to particleCount - 1 do
  begin
    if FParticleCount >= MAX_PARTICLES then
      Break;

    FParticles[FParticleCount].pos := position;

    if FUseFullSphere then
    begin
      // Для полной сферы используем сферические координаты
      angle := GetRandomValue(0, 360) * DEG2RAD;   // азимут (по горизонтали)
      azimuth := GetRandomValue(0, 180) * DEG2RAD; // зенитный угол (от 0 до PI)
      speed := GetRandomValue(50, 200) / 10.0 * FSpeedMultiplier;

      // Сферические координаты в декартовы
      FParticles[FParticleCount].vel := Vector3Create(
        Sin(azimuth) * Cos(angle) * speed,
        Cos(azimuth) * speed,
        Sin(azimuth) * Sin(angle) * speed
      );
    end
    else
    begin
      // Для полусферы (с гравитацией)
      angle := GetRandomValue(0, 360) * DEG2RAD;
      azimuth := GetRandomValue(0, 90) * DEG2RAD;
      speed := GetRandomValue(50, 200) / 10.0 * FSpeedMultiplier;

      FParticles[FParticleCount].vel := Vector3Create(
        Cos(angle) * Sin(azimuth) * speed,
        Cos(azimuth) * speed,
        Sin(angle) * Sin(azimuth) * speed
      );
    end;

    // Добавляем небольшую случайность
    FParticles[FParticleCount].vel.x := FParticles[FParticleCount].vel.x + GetRandomValue(-30, 30) / 10.0;
    FParticles[FParticleCount].vel.y := FParticles[FParticleCount].vel.y + GetRandomValue(-30, 30) / 10.0;
    FParticles[FParticleCount].vel.z := FParticles[FParticleCount].vel.z + GetRandomValue(-30, 30) / 10.0;

    FParticles[FParticleCount].life := 1.0;
    FParticles[FParticleCount].size := GetRandomValue(3, 12) / 10.0 * FSizeMultiplier;
    FParticles[FParticleCount].rotation := GetRandomValue(0, 360) * DEG2RAD;

    Inc(FParticleCount);
  end;

  if particleCount > 0 then
  begin
    FImpactPos := position;
    FActive := True;
    FTime := 0;
  end;
end;

procedure TLaserImpact.SpawnWithNormal(const position, normal: TVector3; particleCount: Integer);
var
  i: Integer;
  angle, azimuth, speed: Single;
  localVel, rightVec, upVec, forwardVec: TVector3;
  rotMatrix: TMatrix;
begin
  if particleCount > MAX_PARTICLES then
    particleCount := MAX_PARTICLES;

  // Проверка на нулевой вектор
  if Vector3Length(normal) < 0.001 then
    Exit;

  // Нормализуем нормаль
  upVec := Vector3Normalize(normal);

  // Находим правый вектор (перпендикулярный нормали и мировому вверх)
  if abs(upVec.y) > 0.99 then
    rightVec := Vector3Normalize(Vector3CrossProduct(Vector3Create(1, 0, 0), upVec))
  else
    rightVec := Vector3Normalize(Vector3CrossProduct(Vector3Create(0, 1, 0), upVec));

  // Находим передний вектор
  forwardVec := Vector3Normalize(Vector3CrossProduct(upVec, rightVec));

  // Создаем матрицу поворота
  rotMatrix := MatrixIdentity();
  rotMatrix.m0 := rightVec.x;
  rotMatrix.m1 := rightVec.y;
  rotMatrix.m2 := rightVec.z;
  rotMatrix.m4 := upVec.x;
  rotMatrix.m5 := upVec.y;
  rotMatrix.m6 := upVec.z;
  rotMatrix.m8 := forwardVec.x;
  rotMatrix.m9 := forwardVec.y;
  rotMatrix.m10 := forwardVec.z;

  for i := 0 to particleCount - 1 do
  begin
    if FParticleCount >= MAX_PARTICLES then
      Break;

    // Случайные углы в полусфере относительно нормали
    angle := GetRandomValue(0, 360) * DEG2RAD;      // угол вокруг нормали
    azimuth := GetRandomValue(0, 90) * DEG2RAD;     // угол отклонения от нормали (0-90°)
    speed := GetRandomValue(80, 250) / 10.0 * FSpeedMultiplier;

    // Вектор в локальном пространстве (нормаль = ось Y)
    localVel := Vector3Create(
      Cos(angle) * Sin(azimuth) * speed,
      Cos(azimuth) * speed,
      Sin(angle) * Sin(azimuth) * speed
    );

    // Преобразуем в мировые координаты
    FParticles[FParticleCount].vel := Vector3Transform(localVel, rotMatrix);
    FParticles[FParticleCount].pos := position;

    // Добавляем случайность
    FParticles[FParticleCount].vel.x := FParticles[FParticleCount].vel.x + GetRandomValue(-20, 20) / 10.0;
    FParticles[FParticleCount].vel.y := FParticles[FParticleCount].vel.y + GetRandomValue(-20, 20) / 10.0;
    FParticles[FParticleCount].vel.z := FParticles[FParticleCount].vel.z + GetRandomValue(-20, 20) / 10.0;

    FParticles[FParticleCount].life := 1.0;
    FParticles[FParticleCount].size := GetRandomValue(3, 12) / 10.0 * FSizeMultiplier;
    FParticles[FParticleCount].rotation := GetRandomValue(0, 360) * DEG2RAD;

    Inc(FParticleCount);
  end;

  if particleCount > 0 then
  begin
    FImpactPos := position;
    FActive := True;
    FTime := 0;
  end;
end;

procedure TLaserImpact.UpdateParticles(dt: Single);
var
  i, alive: Integer;
begin
  // Один проход: обновление + фильтрация
  alive := 0;
  for i := 0 to FParticleCount - 1 do
  begin
    // Пропускаем мертвые частицы
    if FParticles[i].life <= 0 then
      Continue;

    // Применяем гравитацию
    if FHasGravity then
      FParticles[i].vel.y := FParticles[i].vel.y - GRAVITY * dt;

    // Обновляем позицию
    FParticles[i].pos.x := FParticles[i].pos.x + FParticles[i].vel.x * dt;
    FParticles[i].pos.y := FParticles[i].pos.y + FParticles[i].vel.y * dt;
    FParticles[i].pos.z := FParticles[i].pos.z + FParticles[i].vel.z * dt;

    // Затухание скорости (сопротивление воздуха)
    FParticles[i].vel.x := FParticles[i].vel.x * 0.995;
    FParticles[i].vel.y := FParticles[i].vel.y * 0.995;
    FParticles[i].vel.z := FParticles[i].vel.z * 0.995;

    // Уменьшаем жизнь
    FParticles[i].life := FParticles[i].life - dt * 1.2;

    // Вращаем частицу
    FParticles[i].rotation := FParticles[i].rotation + dt * 3;

    // Проверяем жива ли частица после обновления
    if FParticles[i].life > 0.001 then
    begin
      // Если это не та же позиция, копируем данные
      if alive <> i then
        FParticles[alive] := FParticles[i];
      Inc(alive);
    end;
  end;

  FParticleCount := alive;
end;

procedure TLaserImpact.UploadToGPU;
var
  i: Integer;
  scaleFactor: Single;
  posPtr: PVector3;
  rotPtr: PQuaternion;
  scalePtr: PVector3;
begin
  if (FParticleCount = 0) or (not FInstancesLoaded) then
    Exit;

  // Маппим буферы для прямого доступа
  posPtr := R3D_MapInstances(FInstances, R3D_INSTANCE_POSITION, 0, FParticleCount, True);
  rotPtr := R3D_MapInstances(FInstances, R3D_INSTANCE_ROTATION, 0, FParticleCount, True);
  scalePtr := R3D_MapInstances(FInstances, R3D_INSTANCE_SCALE, 0, FParticleCount, True);

  if (posPtr <> nil) and (rotPtr <> nil) and (scalePtr <> nil) then
  begin
    for i := 0 to FParticleCount - 1 do
    begin
      posPtr[i] := FParticles[i].pos;
      rotPtr[i] := QuaternionFromAngleY(FParticles[i].rotation);

      scaleFactor := 0.2 + 0.8 * FParticles[i].life;
      scalePtr[i] := Vector3Create(
        FParticles[i].size * scaleFactor,
        FParticles[i].size * scaleFactor,
        FParticles[i].size * scaleFactor
      );
    end;
  end;

  // Анмаппим буферы
  R3D_UnmapInstances(FInstances, R3D_INSTANCE_POSITION);
  R3D_UnmapInstances(FInstances, R3D_INSTANCE_ROTATION);
  R3D_UnmapInstances(FInstances, R3D_INSTANCE_SCALE);
end;
{procedure TLaserImpact.UploadToGPU;
var
  i: Integer;
  scaleFactor: Single;
begin
  if (FParticleCount = 0) or (not FInstancesLoaded) then
    Exit;

  // Заполняем буферы для живых частиц
  for i := 0 to FParticleCount - 1 do
  begin
    FPositions[i] := FParticles[i].pos;
    FRotations[i] := QuaternionFromAngleY(FParticles[i].rotation);

    // Плавное затухание размера в зависимости от жизни
    scaleFactor := 0.2 + 0.8 * FParticles[i].life;
    FScales[i] := Vector3Create(
      FParticles[i].size * scaleFactor,
      FParticles[i].size * scaleFactor,
      FParticles[i].size * scaleFactor
    );
  end;

  // Загружаем данные в GPU
  R3D_UploadInstances(FInstances, R3D_INSTANCE_POSITION, 0, FParticleCount, @FPositions[0], True);
  R3D_UploadInstances(FInstances, R3D_INSTANCE_ROTATION, 0, FParticleCount, @FRotations[0], True);
  R3D_UploadInstances(FInstances, R3D_INSTANCE_SCALE, 0, FParticleCount, @FScales[0], True);
end; }

procedure TLaserImpact.Update(dt: Single);
begin
  if not FActive then
    Exit;

  // Обновляем таймер эффекта
  FTime := FTime + dt;
  if FTime >= IMPACT_DURATION then
  begin
    FActive := False;
    FParticleCount := 0;
    if FInstancesLoaded then
      ClearInstances;
    Exit;
  end;

  // Обновляем частицы
  UpdateParticles(dt);

  // Если все частицы умерли, деактивируем эффект
  if FParticleCount = 0 then
  begin
    FActive := False;
    if FInstancesLoaded then
      ClearInstances;
    Exit;
  end;

  // Загружаем данные в GPU
  UploadToGPU;
end;

procedure TLaserImpact.Draw;
begin
  if (FParticleCount = 0) or (not FActive) or (not FInstancesLoaded) or (not FMaterialLoaded) or (not FMeshLoaded) then
    Exit;

  // Обновляем цвет и яркость материала если изменились
  FMaterial.emission.color := FParticleColor;
  FMaterial.emission.energy := FBrightness;

  // Рисуем инстансы
  R3D_DrawMeshInstanced(FMesh, FMaterial, FInstances, FParticleCount);
end;

end.
