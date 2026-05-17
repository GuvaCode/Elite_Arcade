unit uAsteroid;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, raylib, raymath, r3d, SpaceEngine,
  Particles, uLaser, uSpaceShip;

const
  MAX_IMPACTS = 16;  // Максимальное количество одновременных эффектов

type

  { TAsteroid }
  TAsteroid = class(TSpaceActor)
  private
    FImpacts: array[0..MAX_IMPACTS-1] of TLaserImpact;  // Пул эффектов
    FRandomRotate: TVector3;
    FRandomRotateSpeed: Single;
    function GetFreeImpact: TLaserImpact;  // Получить свободный эффект
  public
    procedure OnCollision(const Actor: TSpaceActor); override;
    constructor Create(const AParent: TSpaceEngine; Number: Integer; AsteroidPosition: TVector3); reintroduce;
    destructor Destroy; override;
    procedure Update(const DeltaTime: Single); override;
    procedure Render; override;
  end;


  { TBoulder }

  TBoulder = class(TSpaceActor)
  private
    FImpacts: array[0..MAX_IMPACTS-1] of TLaserImpact;  // Пул эффектов
    FExplosionEffect: TExplosionEffect;  // Эффект взрыва при уничтожении
    FRandomRotate: TVector3;
    FRandomRotateSpeed: Single;
    FIsExploding: Boolean;  // Флаг: находится ли булыжник в процессе взрыва
    FExplosionTimer: Single;  // Таймер взрыва
    FRotater: TVector3;
    function GetFreeImpact: TLaserImpact;  // Получить свободный эффект
    procedure SpawnDeathExplosion;  // Спавн взрыва при смерти
    procedure StartExplosion;  // Начать эффект взрыва
  public
    procedure OnCollision(const Actor: TSpaceActor); override;
    constructor Create(const AParent: TSpaceEngine; Number: Integer; BoulderPosition: TVector3); reintroduce;
    destructor Destroy; override;
    procedure Update(const DeltaTime: Single); override;
    procedure Render; override;
  end;

implementation
uses Global;
{ TAsteroid }

function TAsteroid.GetFreeImpact: TLaserImpact;
var
  i: Integer;
begin
  Result := nil;
  for i := 0 to MAX_IMPACTS - 1 do
  begin
    // Ищем неактивный эффект (который уже закончился)
    if not FImpacts[i].Active then
    begin
      Result := FImpacts[i];
      Exit;
    end;
  end;
  // Если все активны - перезаписываем самый старый (первый)
  Result := FImpacts[0];
end;

procedure TAsteroid.OnCollision(const Actor: TSpaceActor);
var
  Impact: TLaserImpact;
begin
  inherited OnCollision(Actor);

  Impact := GetFreeImpact;

  if (Actor is TSpaceShip) and (Actor.GetSpeed > 2.5) then
  begin
    Impact.Spawn(Actor.Position, 10);
    Impact.ParticleColor := SLATEGRAY;
    (Actor as TSpaceShip).ApplyDamage(1, Actor);
  end;

  if (Actor is TLaser) then
  begin
    Impact.Spawn(Actor.Position, 100);
    Impact.ParticleColor := (Actor as TLaser).LaserColor;
    Actor.Dead;
  end;
end;

constructor TAsteroid.Create(const AParent: TSpaceEngine; Number: Integer;
  AsteroidPosition: TVector3);
var
  i: Integer; Model: Pr3d_Model;
begin
  inherited Create(AParent);

  Position := AsteroidPosition;
  DoCollision := TRUE;
  AlignToHorizon := False;
  MaxSpeed := 0;
  IsStatic := True;

  //Scale := 1;
  ColliderType := ctCapsule;
  DoCollision := True;
  AlignToHorizon := False;
  MaxSpeed := 0;
  FRandomRotate := Vector3Create(GetRandomValue(-1, 1), GetRandomValue(-1, 1), GetRandomValue(-1, 1) );
  FRandomRotateSpeed := GetRandomValue(1, 5);
  SetModelByName('data/models/objects/asteroid/asteroid_' + IntToStr(Number) + '.glb');
   CapsuleVector:=cvUp;
 case Number of
  1: begin
       CapsuleHeight:=1.1;
       CapsuleRadius:=1.3;
     end;
  2: begin
       CapsuleHeight:=0.2;
       CapsuleRadius:=1.7;
     end;
  3: begin
       CapsuleHeight:=1.6;
       CapsuleRadius:=1.0;
     end;
  4: begin
       CapsuleHeight:=0.8;
       CapsuleRadius:=1.0;
     end;
  5: begin
       CapsuleHeight:=0.9;
       CapsuleRadius:=1.1;
     end;
  6: begin
       CapsuleHeight:=1.0;
       CapsuleRadius:=0.9;
     end;
  7: begin
       CapsuleHeight:=1.0;
       CapsuleRadius:=1.3;
     end;
  8: begin
       CapsuleHeight:=0.1;
       CapsuleRadius:=1.7;
     end;
  9: begin
       CapsuleHeight:=1.4;
       CapsuleRadius:=1.4;
     end;
  10..11: begin
       CapsuleHeight:=1.0;
       CapsuleRadius:=1.2;
     end;
  12: begin
       CapsuleHeight:=0.6;
       CapsuleRadius:=2.2;
     end;
  13: begin
       CapsuleHeight:=0.8;
       CapsuleRadius:=1.5;
     end;
  14: begin
       CapsuleHeight:=0.8;
       CapsuleRadius:=1.4;
     end;
  15: begin
       CapsuleHeight:=0.8;
       CapsuleRadius:=1.5;
     end;
  end;

  // Настройка материалов модели после загрузки
  Model := nil;
    try
      if Assigned(Engine) and Assigned(Engine.ModelManager) then
        Model := Engine.ModelManager.GetModel(ModelRef);

      if (Model <> nil) and (Model^.materialCount >= 0) then
      begin
        // Настройка ORM параметров для всех материалов
        for i := 0 to Model^.materialCount - 1 do
        begin
          // Можно настроить металличность, шероховатость и т.д.
          Model^.materials[i].orm.occlusion := ASTEROID_MAT_OCCLUSION;
          Model^.materials[i].orm.roughness := ASTEROID_MAT_ROUGHESS;
          Model^.materials[i].orm.metalness := ASTEROID_MAT_MEATALNESS;
        end;
      end;
    except
      // Игнорируем ошибки при настройке материалов
    end;

    // Создаем пул эффектов
    for i := 0 to MAX_IMPACTS - 1 do
    begin
      FImpacts[i] := TLaserImpact.CreateFromFile('data/textures/gfx/Explosion.png', 0.1, False);
      FImpacts[i].UseFullSphere := True;
      FImpacts[i].SpeedMultiplier := 0.05;
      FImpacts[i].ParticleColor := WHITE;
    end;

   ShipType := Asteroid;
end;

destructor TAsteroid.Destroy;
var
  i: Integer;
begin
  for i := 0 to MAX_IMPACTS - 1 do
    FImpacts[i].Free;
  inherited Destroy;
end;

procedure TAsteroid.Update(const DeltaTime: Single);
var i: Integer;
begin
  inherited Update(DeltaTime);
  RotateLocalEuler(FRandomRotate, 5 * DeltaTime);
    // Обновляем все активные эффекты
  for i := 0 to MAX_IMPACTS - 1 do
    FImpacts[i].Update(DeltaTime);
end;

procedure TAsteroid.Render;
var
  i: Integer;
begin
  inherited Render;
  // Рендерим все активные эффекты
  for i := 0 to MAX_IMPACTS - 1 do
    FImpacts[i].Draw();
end;

{ TBoulder }
{ TBoulder }

function TBoulder.GetFreeImpact: TLaserImpact;
var
  i: Integer;
begin
  Result := nil;
  for i := 0 to MAX_IMPACTS - 1 do
  begin
    if not FImpacts[i].Active then
    begin
      Result := FImpacts[i];
      Exit;
    end;
  end;
  Result := FImpacts[0];
end;

procedure TBoulder.SpawnDeathExplosion;
begin
  if FExplosionEffect = nil then
    FExplosionEffect := TExplosionEffect.Create(Position, TrailColor);
end;

procedure TBoulder.StartExplosion;
begin
  if FIsExploding then Exit;

  FIsExploding := True;
  FExplosionTimer := 1.2;  // Длительность анимации взрыва
  SpawnDeathExplosion;

  // Отключаем коллизию, чтобы не было повторных столкновений
  DoCollision := False;

  // Делаем модель невидимой, но эффект взрыва будет виден
  Visible := False;
end;

constructor TBoulder.Create(const AParent: TSpaceEngine; Number: Integer;
  BoulderPosition: TVector3);
var
  i: Integer; Model: Pr3d_Model;
begin
  inherited Create(AParent);

  Position := BoulderPosition;
  DoCollision := TRUE;
  AlignToHorizon := False;
  MaxSpeed := 0.5;  // Высокая максимальная скорость для отлетания
  IsStatic := False;

  FRandomRotate := Vector3Create(GetRandomValue(-1, 1), GetRandomValue(-1, 1), GetRandomValue(-1, 1) );
  FRandomRotateSpeed := GetRandomValue(1, 5);
  // Отключаем автоматическое замедление
  ThrottleResponse := 0;

  // Инициализация переменных взрыва
  FExplosionEffect := nil;
  FIsExploding := False;
  FExplosionTimer := 0;
  Visible := True;

  // Инициализация вращения
  FRotater := Vector3Create(0, 0, 0);

  //Scale := 1;
  ColliderType := ctCapsule;
  DoCollision := True;
  AlignToHorizon := False;

  // Начальная скорость - небольшой случайный дрейф
  Velocity := Vector3Create(0, 0, 0);

  SetModelByName('data/models/objects/asteroid/boulder_' + IntToStr(Number) + '.glb');

  case Number of
    1: begin
         CapsuleVector:=cvForward;
         CapsuleHeight:=0.05;
         CapsuleRadius:=0.2;
       end;
    2..5: begin
         CapsuleVector:=cvForward;
         CapsuleHeight:=0.1;
         CapsuleRadius:=0.1;
       end;
    6: begin
         CapsuleVector:=cvForward;
         CapsuleHeight:=0.4;
         CapsuleRadius:=0.1;
       end;
    7: begin
         CapsuleVector:=cvForward;
         CapsuleHeight:=0.3;
         CapsuleRadius:=0.1;
       end;
    8..9: begin
         CapsuleHeight:=0.1;
         CapsuleRadius:=0.1;
       end;
  end;

  // Настройка материалов модели
  Model := nil;
  try
    if Assigned(Engine) and Assigned(Engine.ModelManager) then
      Model := Engine.ModelManager.GetModel(ModelRef);

    if (Model <> nil) and (Model^.materialCount >= 0) then
    begin
      for i := 0 to Model^.materialCount - 1 do
      begin
        Model^.materials[i].orm.occlusion := ASTEROID_MAT_OCCLUSION;
        Model^.materials[i].orm.roughness := ASTEROID_MAT_ROUGHESS;
        Model^.materials[i].orm.metalness := ASTEROID_MAT_MEATALNESS;
      end;
    end;
  except
    // Игнорируем ошибки
  end;

  // Создаем пул эффектов
  for i := 0 to MAX_IMPACTS - 1 do
  begin
    FImpacts[i] := TLaserImpact.CreateFromFile('data/textures/gfx/Explosion.png', 0.1, False);
    FImpacts[i].UseFullSphere := True;
    FImpacts[i].SpeedMultiplier := 0.05;
    FImpacts[i].ParticleColor := WHITE;
  end;
  ShipType := Boulder;
end;

procedure TBoulder.Update(const DeltaTime: Single);
var
  i: Integer;
  movement: TVector3;
begin
  RotateLocalEuler(FRandomRotate, 5 * DeltaTime);
  // Обработка взрыва
  if FIsExploding then
  begin
    FExplosionTimer := FExplosionTimer - DeltaTime;

    // Обновляем эффект взрыва
    if FExplosionEffect <> nil then
    begin
      FExplosionEffect.Update(DeltaTime);

      // Если эффект взрыва завершился и таймер истек
      if (FExplosionTimer <= 0) and (not FExplosionEffect.IsAlive) then
      begin
        FreeAndNil(FExplosionEffect);
        Dead;
        Exit;
      end;
    end
    else if FExplosionTimer <= 0 then
    begin
      Dead;
      Exit;
    end;

    // Обновляем эффекты
    for i := 0 to MAX_IMPACTS - 1 do
      if FImpacts[i] <> nil then
        FImpacts[i].Update(DeltaTime);

    Exit;
  end;

  // Для живого булыжника - движение по инерции с вращением
  if not FIsExploding then
  begin
    // Движение по инерции
    movement := Vector3Scale(Velocity, DeltaTime);
    Position := Vector3Add(Position, movement);

    // Применяем вращение
    if (FRotater.x <> 0) or (FRotater.y <> 0) or (FRotater.z <> 0) then
    begin
      // Вращаем вокруг всех осей
      if FRotater.x <> 0 then
        RotateLocalEuler(Vector3Create(1, 0, 0), FRotater.x * DeltaTime);
      if FRotater.y <> 0 then
        RotateLocalEuler(Vector3Create(0, 1, 0), FRotater.y * DeltaTime);
      if FRotater.z <> 0 then
        RotateLocalEuler(Vector3Create(0, 0, 1), FRotater.z * DeltaTime);
    end;

    // Обновляем коллайдер
    UpdateCollider;

    // Обновляем матрицу трансформации
    ModelTransform := MatrixMultiply(
      QuaternionToMatrix(Rotation),
      MatrixTranslate(Position.x, Position.y, Position.z)
    );
   // ModelTransform := MatrixMultiply(
    //  MatrixScale(Scale, Scale, Scale),
    //  ModelTransform
  //  );
  end;

  // Обновляем все активные эффекты
  for i := 0 to MAX_IMPACTS - 1 do
    if FImpacts[i] <> nil then
      FImpacts[i].Update(DeltaTime);
end;

procedure TBoulder.OnCollision(const Actor: TSpaceActor);
var
  Impact: TLaserImpact;
  Direction: TVector3;
  RelativeVelocity: Single;
  ImpulseForce: TVector3;
  ShipVelocity: TVector3;
  RandomSpin: TVector3;
begin
  inherited OnCollision(Actor);

  Impact := GetFreeImpact;
  if (Actor is TLaser) then
  begin
    Impact.Spawn(Actor.Position, 100);
    Impact.ParticleColor := (Actor as TLaser).LaserColor;
    Actor.Dead;
    StartExplosion;
    Exit;
  end;

   // Если уже взрываемся - не обрабатываем новые коллизии
  if FIsExploding then Exit;


 {
  Impact := GetFreeImpact;

  // Столкновение с лазером - взрыв
  if (Actor is TLaser) then
  begin
    Impact.Spawn(Actor.Position, 100);
    Impact.ParticleColor := (Actor as TLaser).LaserColor;

    // Начинаем эффект взрыва
    StartExplosion;
    Actor.Dead;
    Exit;
  end;
  }
  // Столкновение с кораблем - отталкивание
  if (Actor is TSpaceShip) then
  begin
    // Создаем эффект искр при столкновении
    Impact.Spawn(Actor.Position, 10);
    Impact.ParticleColor := SLATEGRAY;

    // Получаем скорость корабля
    ShipVelocity := Actor.Velocity;

    // Вычисляем направление отталкивания (от корабля к булыжнику)
    Direction := Vector3Subtract(Position, Actor.Position);
    Direction := Vector3Normalize(Direction);

    // Относительная скорость столкновения
    RelativeVelocity := Vector3Length(Vector3Subtract(ShipVelocity, Velocity));

    // Сила отталкивания зависит от относительной скорости
    ImpulseForce := Vector3Scale(Direction, RelativeVelocity * 0.5);

    // Применяем импульс к булыжнику
    Velocity := Vector3Add(Velocity, ImpulseForce);

    // Ограничиваем максимальную скорость
    if Vector3Length(Velocity) > MaxSpeed then
      Velocity := Vector3Scale(Vector3Normalize(Velocity), MaxSpeed);

    // Задаем случайное вращение при столкновении
    // Сила вращения зависит от силы удара
    RandomSpin := Vector3Create(
      (Random - 0.5) * RelativeVelocity * 2.0,   // Вращение вокруг X
      (Random - 0.5) * RelativeVelocity * 2.0,   // Вращение вокруг Y
      (Random - 0.5) * RelativeVelocity * 2.0    // Вращение вокруг Z
    );

    // Добавляем вращение к существующему
    FRotater := Vector3Add(FRotater, RandomSpin);

    // Также немного замедляем корабль (передача импульса)
    (Actor as TSpaceShip).Velocity := Vector3Subtract(
      ShipVelocity,
      Vector3Scale(ImpulseForce, 0.2)
    );

    // Наносим урон кораблю в зависимости от силы удара
    (Actor as TSpaceShip).ApplyDamage(RelativeVelocity * 0.5, Actor);
  end;
end;

destructor TBoulder.Destroy;
var
  i: Integer;
begin
  for i := 0 to MAX_IMPACTS - 1 do
    if FImpacts[i] <> nil then
      FImpacts[i].Free;

  if FExplosionEffect <> nil then
    FreeAndNil(FExplosionEffect);

  inherited Destroy;
end;

procedure TBoulder.Render;
var
  i: Integer;
begin
  // Рендерим эффект взрыва (всегда, даже если булыжник невидим)
  if FExplosionEffect <> nil then
    FExplosionEffect.Draw;

  // Рендерим сам булыжник только если он не взрывается
  if not FIsExploding then
    inherited Render;

  // Рендерим все активные эффекты попаданий
  for i := 0 to MAX_IMPACTS - 1 do
    if FImpacts[i] <> nil then
      FImpacts[i].Draw();
end;

end.
