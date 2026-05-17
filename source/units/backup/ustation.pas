unit uStation;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, raylib, raymath, r3d, SpaceEngine, Enhanced,
  Particles, uLaser;

const
  MAX_IMPACTS = 16;  // Максимальное количество одновременных эффектов

type

  TStationClass = (stcCoriolis, stcHermit, stcDodo, stcIco);

  { TSpaceStation }
  TSpaceStation = class(TSpaceActor)
  private
    FImpacts: array[0..MAX_IMPACTS-1] of TLaserImpact;  // Пул эффектов
    FStationClass: TStationClass;
    function GetFreeImpact: TLaserImpact;  // Получить свободный эффект
  public
    procedure OnCollision(const Actor: TSpaceActor); override;
    constructor Create(const AParent: TSpaceEngine; StationClass: TStationClass); reintroduce;
    destructor Destroy; override;
    procedure Update(const DeltaTime: Single); override;
    procedure Render; override;
  end;

implementation

uses global, uSpaceShip;

{ TSpaceStation }

function TSpaceStation.GetFreeImpact: TLaserImpact;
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

procedure TSpaceStation.OnCollision(const Actor: TSpaceActor);
var
  Impact: TLaserImpact;
begin
  inherited OnCollision(Actor);

  Impact := GetFreeImpact;

  if (Actor is TSpaceShip) and ((Actor as TSpaceShip).MaxSpeed > 2.0) then
  begin
  //  Impact.Spawn(Actor.Position, 10);
   // Impact.ParticleColor := SLATEGRAY;
   // (Actor as TSpaceShip).ApplyDamage((Actor as TSpaceShip).GetSpeed * 50, Actor);
  end;

  {
  if (Actor is TSpaceActor) then
  begin
    Impact.Spawn(Actor.Position, 300);
    Impact.ParticleColor := WHITE;
  end; }

  if (Actor is TLaser) then
  begin
    Impact.Spawn(Actor.Position, 100);
    Impact.ParticleColor := (Actor as TLaser).LaserColor;
    Actor.Dead;
  end;
end;

constructor TSpaceStation.Create(const AParent: TSpaceEngine; StationClass: TStationClass);
var
  i: Integer; Model: Pr3d_Model;
begin
  inherited Create(AParent);

  case StationClass of
    stcCoriolis:
      begin
        SetModelWithEnhancedByName('data/models/stations/coriolis.glb',
        'data/models/stations/coriolis_collider.glb');
        EnhancedCollider :=CreateEnhancedColliderFromModel(EnhancedModel);// := ;
      end;

    stcHermit:
      begin
        SetModelWithEnhancedByName('data/models/stations/hermit.glb',
        'data/models/stations/hermit_collider.glb');
       // ActorModel := StationHermit;
       // EnhancedModel := HermitCollider;
      end;

    stcDodo:
      begin
        SetModelWithEnhancedByName('data/models/stations/dodo.glb',
        'data/models/stations/dodo_collider.glb');
       // ActorModel := StationDodo;
       // EnhancedModel := DodoCollider;
      end;

    stcIco:
      begin
       SetModelWithEnhancedByName('data/models/stations/ico.glb',
        'data/models/stations/ico_collider.glb');
      //  ActorModel := StationIco;
       // EnhancedModel := IcoCollider;
      end;
  end;

  EnhancedCollider := CreateEnhancedColliderFromModel(EnhancedModel);
  FStationClass := StationClass;
  ColliderType :=  ctMesh;

  if StationClass = stcHermit then
    Position := Vector3Create(50, 50, 50) else
    Position := Vector3Create(0, 0, 50);

  DoCollision := TRUE;
  AlignToHorizon := False;
  MaxSpeed := 0;
  IsStatic := True;
  self.ShipType:=Station;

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
        Model^.materials[i].orm.occlusion := MAT_OCCLUSION;
        Model^.materials[i].orm.roughness := MAT_ROUGHESS;
        Model^.materials[i].orm.metalness := MAT_MEATALNESS;
      end;
    end;

    if (Model <> nil) and (Model^.materialCount > 0) and (FStationClass = stcHermit) then
    begin // если отшельник меняем основной материал
      Model^.materials[2].orm.occlusion := ASTEROID_MAT_OCCLUSION;
      Model^.materials[2].orm.roughness := ASTEROID_MAT_ROUGHESS;
      Model^.materials[2].orm.metalness := ASTEROID_MAT_MEATALNESS;

    end;
  except
    // Игнорируем ошибки при настройке материалов
  end;


  // Создаем пул эффектов
  for i := 0 to MAX_IMPACTS - 1 do
  begin
   // FImpacts[i] := TLaserImpact.CreateFromFile('data/textures/gfx/Explosion.png', 0.25, False);
    FImpacts[i] := TLaserImpact.Create(0.25, False);
    FImpacts[i].UseFullSphere := True;
    FImpacts[i].SpeedMultiplier := 0.05;
    FImpacts[i].ParticleColor := WHITE;
  //  FImpacts[i].Active := False;  // Изначально неактивны
  end;
end;

destructor TSpaceStation.Destroy;
var
  i: Integer;
begin
  for i := 0 to MAX_IMPACTS - 1 do
    FImpacts[i].Free;
  inherited Destroy;
end;

procedure TSpaceStation.Update(const DeltaTime: Single);
const
  MinEnergy = 0;
  MaxEnergy = 1;
  PulseDuration = 1.0;
var
  PulseFactor: Single;
  i: Integer;
  Model: PR3D_Model;
begin
  inherited Update(DeltaTime);
  RotateLocalEuler(Vector3Create(0, 0, 1), 2 * DeltaTime);

  PulseFactor := (Sin(GetTime() * (PI / PulseDuration)) + 1) * 3;

  if Assigned(Engine.ModelManager) then
    Model := Engine.ModelManager.GetModel(ModelRef)
  else
    Model := nil;

  case FStationClass of
    stcCoriolis:
      begin
        Model^.materials[3].emission.color := RED;
        Model^.materials[3].emission.energy := Lerp(MinEnergy, MaxEnergy, PulseFactor);
      end;

    stcDodo:
      begin
        Model^.materials[2].emission.color := WHITE;
        Model^.materials[2].emission.energy := Lerp(MinEnergy, MaxEnergy, PulseFactor);
      end;

    stcIco:
      begin
        Model^.materials[1].emission.color := WHITE;
        Model^.materials[1].emission.energy := Lerp(MinEnergy, MaxEnergy, PulseFactor);
      end;
  end;

  // Обновляем все активные эффекты
  for i := 0 to MAX_IMPACTS - 1 do
    FImpacts[i].Update(DeltaTime);
end;

procedure TSpaceStation.Render;
var
  i: Integer;
begin
  inherited Render;
  // Рендерим все активные эффекты
  for i := 0 to MAX_IMPACTS - 1 do
    FImpacts[i].Draw();
end;

end.
