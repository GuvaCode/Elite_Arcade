unit uPlanet;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, SpaceEngine, raylib, raymath, r3d, EliteUniverse, Global, Particles;

const
  shaderPathPlanet = 'data/shaders/planet_shader.glsl';

  PlanetTypeNames: array[TPlanetType] of PChar = (
    'DESERT', 'TROPICAL', 'SUBTROPICAL', 'ICE', 'FOREST', 'VOLCANIC', 'OCEAN', 'LAVA'
  );

const
  MAX_IMPACTS = 16;  // Максимальное количество одновременных эффектов
type
  { TPlanet }
  TPlanet = class(TSpaceActor)
  private
    FPlanetMesh, FPlanetClodsMesh, FPlanetAtmosphereMesh: TR3D_Mesh;
    FPlanetMaterial, FPlanetClodsMaterial, FPlanetAtmosphereMaterial: TR3D_Material;
    FRings: Integer;
    FSlices: Integer;
    FAtmosphereColor: TColorB;
    FImpacts: array[0..MAX_IMPACTS-1] of TLaserImpact;  // Пул эффектов
    function SeedPlanet(inseed: integer): integer;
    function GetFreeImpact: TLaserImpact;  // Получить свободный эффект
  public
    constructor Create(const AParent: TSpaceEngine; Index: integer); reintroduce;
    destructor Destroy; override;
    procedure Render; override;
    procedure Update(const DeltaTime: Single); override;
    procedure SetPlanetIndex(indx: Integer);
    procedure OnCollision(const Actor: TSpaceActor); override;
    // Свойства для чтения
    property PlanetMesh: TR3D_Mesh read FPlanetMesh;
    property PlanetMaterial: TR3D_Material read FPlanetMaterial;
  end;

implementation
uses uSpaceShip;


{ TPlanet }

procedure TPlanet.SetPlanetIndex(indx: Integer);
var PlanetNumber, i: integer;
begin
 //Scale := 1.0;
 DoCollision := True;
 AlignToHorizon := False;
 MaxSpeed := 0;
 IsStatic := True;
 ColliderType := ctSphere;
 SphereRadius := 120;
 IsTrigger := True;
 FRings := 128;
 FSlices := 256;
 PlanetNumber := Self.SeedPlanet(indx);
 Position := Vector3Create(0, 0, 400);
 FPlanetMesh := R3D_GenMeshSphere(100, FRings, FSlices);
 FPlanetMaterial := R3D_MATERIAL_BASE();
 FPlanetMaterial.albedo.texture := PlanetTexture[PlanetNumber];

 FPlanetClodsMesh := R3D_GenMeshSphere(100.5, FRings, FSlices);
 FPlanetClodsMaterial := R3D_MATERIAL_BASE();
 FPlanetClodsMaterial.transparencyMode := R3D_TRANSPARENCY_ALPHA;
 FPlanetClodsMaterial.albedo.texture := PlanetTexture[36];
 FPlanetClodsMaterial.albedo.color := ColorCreate(255, 255, 255, 255);

 FPlanetAtmosphereMesh := R3D_GenMeshSphere(120, FRings, FSlices);
 FPlanetAtmosphereMaterial := R3D_MATERIAL_BASE();
 FPlanetAtmosphereMaterial.transparencyMode := R3D_TRANSPARENCY_ALPHA;
 FPlanetAtmosphereMaterial.albedo.color := FAtmosphereColor;
 // Создаем пул эффектов
for i := 0 to MAX_IMPACTS - 1 do
begin
 FImpacts[i] := TLaserImpact.Create(0.05, False);
 FImpacts[i].UseFullSphere := False;
 FImpacts[i].SpeedMultiplier := 0.05;
 FImpacts[i].ParticleColor := WHITE;
//  FImpacts[i].Active := False;  // Изначально неактивны
end;

end;

procedure TPlanet.OnCollision(const Actor: TSpaceActor);
var
  Impact: TLaserImpact;
  velDir: TVector3;
  speed: Single;
begin
  inherited OnCollision(Actor);

  if not (Actor is TSpaceShip) then Exit;

  // Направление пламени — ПРОТИВ скорости (назад, за кораблём)
  speed := Vector3Length(Actor.Velocity);
  if speed < 0.1 then
    velDir := Vector3Negate(Actor.GetForward())
  else
    velDir := Vector3Negate(Vector3Normalize(Actor.Velocity));

  // Основное пламя — оранжевое, медленное, тянется за кораблём
  Impact := GetFreeImpact;
  if Impact <> nil then
  begin
    Impact.ParticleColor := ColorCreate(255, 140, 30, 255);
    Impact.Brightness := 15.0;
    Impact.SpeedMultiplier := 0.08;
    Impact.UseFullSphere := False;
    Impact.SpawnWithNormal(Actor.Position, velDir, 20);
  end;

  // Ядро пламени — жёлтое, быстрее
  Impact := GetFreeImpact;
  if Impact <> nil then
  begin
    Impact.ParticleColor := ColorCreate(255, 220, 80, 255);
    Impact.Brightness := 20.0;
    Impact.SpeedMultiplier := 0.12;
    Impact.UseFullSphere := False;
    Impact.SpawnWithNormal(Actor.Position, velDir, 12);
  end;

  // Горячая точка — белая, у корпуса
  Impact := GetFreeImpact;
  if Impact <> nil then
  begin
    Impact.ParticleColor := ColorCreate(255, 255, 220, 255);
    Impact.Brightness := 25.0;
    Impact.SpeedMultiplier := 0.04;
    Impact.UseFullSphere := False;
    Impact.SpawnWithNormal(Actor.Position, velDir, 8);
  end;

  // Красные края — медленные, тлеющие
  Impact := GetFreeImpact;
  if Impact <> nil then
  begin
    Impact.ParticleColor := ColorCreate(180, 40, 5, 255);
    Impact.Brightness := 8.0;
    Impact.SpeedMultiplier := 0.05;
    Impact.UseFullSphere := False;
    Impact.SpawnWithNormal(Actor.Position, velDir, 10);
  end;

  (Actor as TSpaceShip).ApplyDamage(0.3, Actor);
end;

function TPlanet.SeedPlanet(inseed: integer): integer;
begin
   // Ограничиваем входной диапазон
  if inseed < 0 then inseed := 0;
  if inseed > 256 then inseed := 256;

  // Простая хеш-функция для равномерного распределения 0..256 -> 0..35
  Result := (inseed * 12345 + 6789) mod 36;
end;

function TPlanet.GetFreeImpact: TLaserImpact;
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

constructor TPlanet.Create(const AParent: TSpaceEngine; Index: integer);
var i: integer;
begin
  inherited Create(AParent);
  FAtmosphereColor := ColorCreate(255, 255, 255, 1);
  SetPlanetIndex(Index);
  ShipType := Planet;
end;

destructor TPlanet.Destroy;
begin
  R3D_UnloadMesh(FPlanetMesh);
  R3D_UnloadMesh(FPlanetClodsMesh);
  R3D_UnloadMesh(FPlanetAtmosphereMesh);
  inherited Destroy;
end;

procedure TPlanet.Render;
var i: integer;
begin
  R3D_DrawMeshEx(FPlanetMesh, FPlanetMATERIAL, Position, self.Rotation, vector3Create(1.0,1.0,1.0) );
  R3D_DrawMeshEx(FPlanetClodsMesh, FPlanetClodsMaterial, Position,QuaternionInvert(self.Rotation), vector3Create(1.0,1.0,1.0) );
  R3D_DrawMesh(FPlanetAtmosphereMesh, FPlanetAtmosphereMaterial, Position, 1.0);
   // Рендерим все активные эффекты
  for i := 0 to MAX_IMPACTS - 1 do
    FImpacts[i].Draw();
end;

procedure TPlanet.Update(const DeltaTime: Single);
var i: integer;
begin
  inherited Update(DeltaTime);
//RotateLocalEuler(Vector3Create(0, 1, 0), 0.5 * DeltaTime);

    // Обновляем все активные эффекты
  //for i := 0 to MAX_IMPACTS - 1 do
  //  FImpacts[i].Update(DeltaTime);
end;


end.
