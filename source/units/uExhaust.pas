unit uExhaust;
{$mode ObjFPC}{$H+}
interface

uses
  SysUtils, Math, raylib, raymath, r3d;

const
  EXHAUST_MAX = 512;
  EXHAUST_LIFETIME = 0.8;
  EXHAUST_MAX_NOZZLES = 4;

type
  TExhaustParticle = record
    pos: TVector3;
    vel: TVector3;
    life: Single;
    size: Single;
  end;

  TExhaustNozzle = record
    Offset: TVector3;
    Radius: Single;
  end;

  TEngineExhaust = class
  private
    FParticles: array[0..EXHAUST_MAX-1] of TExhaustParticle;
    FCount: Integer;
    FActive: Boolean;

    FPositions: array[0..EXHAUST_MAX-1] of TVector3;
    FRotations: array[0..EXHAUST_MAX-1] of TQuaternion;
    FScales: array[0..EXHAUST_MAX-1] of TVector3;

    FMesh: TR3D_Mesh;
    FMaterial: TR3D_Material;
    FInstances: TR3D_InstanceBuffer;
    FTexture: TTexture;
    FMeshLoaded: Boolean;
    FMaterialLoaded: Boolean;
    FInstancesLoaded: Boolean;

    FColor: TColorB;
    FSpeed: Single;
    FBaseSize: Single;
    FSpread: Single;

    FNozzles: array[0..EXHAUST_MAX_NOZZLES-1] of TExhaustNozzle;
    FNozzleCount: Integer;

    procedure UpdateParticles(dt: Single);
    procedure UploadToGPU;
    procedure ClearInstances;
  public
    constructor Create;
    destructor Destroy; override;
    procedure AddNozzle(const AOffset: TVector3; ARadius: Single);
    procedure ClearNozzles;
    procedure Emit(const Position, Forward: TVector3; Throttle: Single; dt: Single);
    procedure Update(dt: Single);
    procedure Draw;

    property Color: TColorB read FColor write FColor;
    property EmitSpeed: Single read FSpeed write FSpeed;
    property BaseSize: Single read FBaseSize write FBaseSize;
    property EmitSpread: Single read FSpread write FSpread;
  end;

implementation

constructor TEngineExhaust.Create;
var
  i: Integer;
  image: TImage;
begin
  inherited Create;

  FCount := 0;
  FActive := False;
  FColor := ColorCreate(100, 180, 255, 255);
  FSpeed := 15.0;
  FBaseSize := 0.12;
  FSpread := 0.15;
  FNozzleCount := 0;

  // По умолчанию одно сопло по центру
  FNozzles[0].Offset := Vector3Create(0, 0, -0.3);
  FNozzles[0].Radius := 0.1;
  FNozzleCount := 1;

  FMeshLoaded := False;
  FMaterialLoaded := False;
  FInstancesLoaded := False;

  for i := 0 to EXHAUST_MAX - 1 do
  begin
    FParticles[i].pos := Vector3Zero;
    FParticles[i].vel := Vector3Zero;
    FParticles[i].life := 0;
    FParticles[i].size := 0;
    FPositions[i] := Vector3Zero;
    FRotations[i] := QuaternionIdentity;
    FScales[i] := Vector3Zero;
  end;

  // Меш — маленький квад
  FillChar(FMesh, SizeOf(TR3D_Mesh), 0);
  FMesh := R3D_GenMeshQuad(1.0, 1.0, 1, 1, Vector3Create(0, 0, 1));
  FMesh.shadowCastMode := R3D_SHADOW_CAST_DISABLED;
  FMeshLoaded := True;

  // Текстура — мягкий круг
  image := GenImageGradientRadial(32, 32, 0.0, WHITE, BLACK);
  FTexture := LoadTextureFromImage(image);
  UnloadImage(image);

  // Материал
  FillChar(FMaterial, SizeOf(TR3D_Material), 0);
  FMaterial := R3D_GetDefaultMaterial();
  FMaterial.billboardMode := R3D_BILLBOARD_FRONT;
  FMaterial.blendMode := R3D_BLEND_ADDITIVE;
  FMaterial.albedo.texture := R3D_GetBlackTexture();
  FMaterial.emission.texture := FTexture;
  FMaterial.emission.energy := 15.0;
  FMaterial.emission.color := FColor;
  FMaterialLoaded := True;

  // Instance buffer
  FillChar(FInstances, SizeOf(TR3D_InstanceBuffer), 0);
  FInstances := R3D_LoadInstanceBuffer(EXHAUST_MAX,
    R3D_INSTANCE_POSITION or R3D_INSTANCE_ROTATION or R3D_INSTANCE_SCALE);
  FInstancesLoaded := True;
end;

destructor TEngineExhaust.Destroy;
begin
  if FInstancesLoaded then
    R3D_UnloadInstanceBuffer(FInstances);
  if FMaterialLoaded then
    R3D_UnloadMaterial(FMaterial);
  if FMeshLoaded then
    R3D_UnloadMesh(FMesh);
  if FTexture.id <> 0 then
    UnloadTexture(FTexture);
  inherited;
end;

procedure TEngineExhaust.AddNozzle(const AOffset: TVector3; ARadius: Single);
begin
  if FNozzleCount >= EXHAUST_MAX_NOZZLES then Exit;
  FNozzles[FNozzleCount].Offset := AOffset;
  FNozzles[FNozzleCount].Radius := ARadius;
  Inc(FNozzleCount);
end;

procedure TEngineExhaust.ClearNozzles;
begin
  FNozzleCount := 0;
end;

procedure TEngineExhaust.ClearInstances;
var
  i: Integer;
begin
  for i := 0 to EXHAUST_MAX - 1 do
  begin
    FPositions[i] := Vector3Zero;
    FRotations[i] := QuaternionIdentity;
    FScales[i] := Vector3Zero;
  end;
  R3D_UploadInstances(FInstances, R3D_INSTANCE_POSITION, 0, EXHAUST_MAX, @FPositions[0], True);
  R3D_UploadInstances(FInstances, R3D_INSTANCE_ROTATION, 0, EXHAUST_MAX, @FRotations[0], True);
  R3D_UploadInstances(FInstances, R3D_INSTANCE_SCALE, 0, EXHAUST_MAX, @FScales[0], True);
end;

procedure TEngineExhaust.Emit(const Position, Forward: TVector3; Throttle: Single; dt: Single);
var
  i, j, spawnCount, perNozzle: Integer;
  nozzleWorldPos, spread: TVector3;
  nozzleUp, nozzleRight: TVector3;
  speed, sz, r: Single;
begin
  if Throttle < 0.05 then Exit;
  if FNozzleCount = 0 then Exit;

  // Частиц на сопло
  perNozzle := Round(3 + Throttle * 8);

  for j := 0 to FNozzleCount - 1 do
  begin
    spawnCount := perNozzle;
    if FCount + spawnCount > EXHAUST_MAX then
      spawnCount := EXHAUST_MAX - FCount;

    // Мировая позиция сопла
    nozzleWorldPos := Vector3Add(Position,
      Vector3RotateByQuaternion(FNozzles[j].Offset, QuaternionFromMatrix(
        MatrixMultiply(QuaternionToMatrix(QuaternionIdentity),
          MatrixTranslate(Position.x, Position.y, Position.z)))));

    // Упрощённо: offset поворачивается вместе с кораблём
    nozzleWorldPos := Vector3Add(Position,
      Vector3Scale(Forward, FNozzles[j].Offset.z));

    // Правый и верхний векторы для разброса вокруг сопла
    if abs(Forward.y) > 0.99 then
      nozzleRight := Vector3Normalize(Vector3CrossProduct(Vector3Create(1, 0, 0), Forward))
    else
      nozzleRight := Vector3Normalize(Vector3CrossProduct(Vector3Create(0, 1, 0), Forward));
    nozzleUp := Vector3Normalize(Vector3CrossProduct(Forward, nozzleRight));

    r := FNozzles[j].Radius;

    for i := 0 to spawnCount - 1 do
    begin
      if FCount >= EXHAUST_MAX then Break;

      // Позиция — вокруг сопла с разбросом
      spread := Vector3Create(
        (GetRandomValue(-100, 100) / 100.0) * r,
        (GetRandomValue(-100, 100) / 100.0) * r,
        0);
      FParticles[FCount].pos := Vector3Add(nozzleWorldPos, spread);

      // Скорость — назад + малый разброс
      speed := FSpeed * (0.7 + Throttle * 0.6) * (0.85 + GetRandomValue(0, 30) / 100.0);
      spread := Vector3Create(
        GetRandomValue(-Round(FSpread * 50), Round(FSpread * 50)) / 100.0,
        GetRandomValue(-Round(FSpread * 50), Round(FSpread * 50)) / 100.0,
        0);
      FParticles[FCount].vel := Vector3Add(
        Vector3Scale(Forward, -speed),
        Vector3Add(
          Vector3Scale(nozzleRight, spread.x * speed * 0.3),
          Vector3Scale(nozzleUp, spread.y * speed * 0.3)));

      FParticles[FCount].life := 1.0;
      sz := FBaseSize * (0.4 + Throttle * 0.6) * (0.7 + GetRandomValue(0, 50) / 100.0);
      FParticles[FCount].size := sz;

      Inc(FCount);
    end;
  end;

  if FCount > 0 then
    FActive := True;
end;

procedure TEngineExhaust.UpdateParticles(dt: Single);
var
  i, alive: Integer;
  decay: Single;
begin
  alive := 0;
  for i := 0 to FCount - 1 do
  begin
    if FParticles[i].life <= 0 then Continue;

    // Движение
    FParticles[i].pos.x := FParticles[i].pos.x + FParticles[i].vel.x * dt;
    FParticles[i].pos.y := FParticles[i].pos.y + FParticles[i].vel.y * dt;
    FParticles[i].pos.z := FParticles[i].pos.z + FParticles[i].vel.z * dt;

    // Затухание скорости (сопротивление воздуха)
    FParticles[i].vel.x := FParticles[i].vel.x * 0.995;
    FParticles[i].vel.y := FParticles[i].vel.y * 0.995;
    FParticles[i].vel.z := FParticles[i].vel.z * 0.995;

    // Жизнь
    decay := dt * 1.2;
    FParticles[i].life := FParticles[i].life - decay;

    if FParticles[i].life > 0.001 then
    begin
      if alive <> i then
        FParticles[alive] := FParticles[i];
      Inc(alive);
    end;
  end;
  FCount := alive;
end;

procedure TEngineExhaust.UploadToGPU;
var
  i: Integer;
  scaleFactor, alpha: Single;
begin
  if FCount = 0 then Exit;

  for i := 0 to FCount - 1 do
  begin
    FPositions[i] := FParticles[i].pos;
    FRotations[i] := QuaternionIdentity;

    // Начинается ярким и крупным, затем уменьшается
    alpha := FParticles[i].life;
    scaleFactor := FParticles[i].size * (0.3 + 0.7 * alpha);
    FScales[i] := Vector3Create(scaleFactor, scaleFactor, scaleFactor);
  end;

  R3D_UploadInstances(FInstances, R3D_INSTANCE_POSITION, 0, FCount, @FPositions[0], True);
  R3D_UploadInstances(FInstances, R3D_INSTANCE_ROTATION, 0, FCount, @FRotations[0], True);
  R3D_UploadInstances(FInstances, R3D_INSTANCE_SCALE, 0, FCount, @FScales[0], True);
end;

procedure TEngineExhaust.Update(dt: Single);
begin
  if not FActive then Exit;

  UpdateParticles(dt);

  if FCount = 0 then
  begin
    FActive := False;
    ClearInstances;
    Exit;
  end;

  UploadToGPU;
end;

procedure TEngineExhaust.Draw;
begin
  if (FCount = 0) or (not FActive) then Exit;

  FMaterial.emission.color := FColor;
  FMaterial.emission.energy := 7.5;
  R3D_DrawMeshInstanced(FMesh, FMaterial, FInstances, FCount);
end;

end.
