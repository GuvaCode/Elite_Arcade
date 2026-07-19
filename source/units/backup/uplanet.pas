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
    FPlanetShader: PR3D_SurfaceShader;
    FPlanetType: Integer;
    FRings: Integer;
    FSlices: Integer;
    FCloudAngle: Single;
    FAtmosphereColor: TColorB;
    FcamDist: Single;
    FImpacts: array[0..MAX_IMPACTS-1] of TLaserImpact;
    function GetFreeImpact: TLaserImpact;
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
var i: integer;
  val: integer;
  t: single;
begin
 DoCollision := True;
 AlignToHorizon := False;
 MaxSpeed := 0;
 IsStatic := True;
 ColliderType := ctSphere;
 SphereRadius := 100;
 IsTrigger := True;
 FRings := 64;
 FSlices := 64;
 Position := Vector3Create(0, 0, 0);

 FPlanetType := Ord(Universe.GetPlanetType(indx));

 FPlanetMesh := R3D_GenMeshSphere(80, FRings, FSlices);
 FPlanetMaterial := R3D_MATERIAL_BASE();

 // Загружаем процедурный шейдер вместо текстуры
 FPlanetShader := R3D_LoadSurfaceShader(PAnsiChar(shaderPathPlanet));
 if FPlanetShader <> nil then
 begin
   FPlanetMaterial.shader := FPlanetShader;
   val := FPlanetType;
   R3D_SetSurfaceShaderUniform(FPlanetShader, 'planetType', @val);
   t := 0.0;
   R3D_SetSurfaceShaderUniform(FPlanetShader, 'u_time', @t);
 end;

 FPlanetClodsMesh := R3D_GenMeshSphere(80.5, FRings, FSlices);
 FPlanetClodsMaterial := R3D_MATERIAL_BASE();
 FPlanetClodsMaterial.transparencyMode := R3D_TRANSPARENCY_ALPHA;
 FPlanetClodsMaterial.albedo.texture := PlanetTexture[0];
 FPlanetClodsMaterial.albedo.color := ColorCreate(255, 255, 255, 255);

 FPlanetAtmosphereMesh := R3D_GenMeshSphere(100, FRings, FSlices);
 FPlanetAtmosphereMaterial := R3D_MATERIAL_BASE();
 FPlanetAtmosphereMaterial.transparencyMode := R3D_TRANSPARENCY_ALPHA;
 FPlanetAtmosphereMaterial.albedo.color := FAtmosphereColor;

 for i := 0 to MAX_IMPACTS - 1 do
 begin
  FImpacts[i] := TLaserImpact.Create(0.05, False);
  FImpacts[i].UseFullSphere := False;
  FImpacts[i].SpeedMultiplier := 0.05;
  FImpacts[i].ParticleColor := WHITE;
 end;

end;

procedure TPlanet.OnCollision(const Actor: TSpaceActor);
var
  Ship: TSpaceShip;
  Impact: TLaserImpact;
  speed, speedFactor: Single;
  count, i: Integer;
begin
  inherited OnCollision(Actor);

  if not (Actor is TSpaceShip) then Exit;

  Ship := Actor as TSpaceShip;
  speed := Vector3Length(Actor.Velocity);
  speedFactor := Clamp(speed / 10.0, 0.5, 3.0);

  // Активируем нагрев обшивки
  Ship.SetInAtmosphere(True);

  // Разброс мелких частиц по сфере — мало и мелко
  count := Round(3 + 3 * speedFactor);
  for i := 0 to 1 do
  begin
    Impact := GetFreeImpact;
    if Impact <> nil then
    begin
      if i = 0 then
        Impact.ParticleColor := ColorCreate(255, 180, 60, 255)  // оранжевые искры
      else
        Impact.ParticleColor := ColorCreate(255, 100, 20, 255); // красное тление
      Impact.Brightness := 6.0 + 3.0 * speedFactor;
      Impact.SpeedMultiplier := 0.08 + 0.03 * speedFactor;
      Impact.UseFullSphere := True;
      Impact.Spawn(Actor.Position, count);
    end;
  end;

  Ship.ApplyDamage(0.15 + 0.025 * speed, Actor);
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
  FCloudAngle := 0.0;
  SetPlanetIndex(Index);
  ShipType := Planet;
end;

destructor TPlanet.Destroy;
var
  i: Integer;
begin
  for i := Low(FImpacts) to High(FImpacts) do
    FImpacts[i].Free;
  if FPlanetShader <> nil then
    R3D_UnloadSurfaceShader(FPlanetShader);
  R3D_UnloadMesh(FPlanetMesh);
  R3D_UnloadMesh(FPlanetClodsMesh);
  R3D_UnloadMesh(FPlanetAtmosphereMesh);
  inherited Destroy;
end;

procedure TPlanet.Render;
var
  i: Integer;

begin
  R3D_DrawMeshEx(FPlanetMesh, FPlanetMATERIAL, Position, self.Rotation, vector3Create(1.0,1.0,1.0));



    R3D_DrawMeshEx(FPlanetClodsMesh, FPlanetClodsMaterial, Position, self.Rotation, vector3Create(1.0,1.0,1.0));
    R3D_DrawMesh(FPlanetAtmosphereMesh, FPlanetAtmosphereMaterial, Position, 1.0);


  for i := 0 to MAX_IMPACTS - 1 do
    FImpacts[i].Draw();
end;

procedure TPlanet.Update(const DeltaTime: Single);
var i: integer;
    t: Single;
begin
  inherited Update(DeltaTime);
  RotateLocalEuler(Vector3Create(0, 1, 0), 0.35 * DeltaTime);
        // Облака и атмосфера только на близком расстоянии (<500)
  FcamDist := Vector3Distance(Position, CameraPosition);

  // Обновляем время в шейдере
  if (FPlanetShader <> nil) and (FcamDist < 400) then
  begin
   t := GetTime() * 0.05; // скорость анимации поверхности
   R3D_SetSurfaceShaderUniform(FPlanetShader, 'u_time', @t); //
  end;

  for i := 0 to MAX_IMPACTS - 1 do
    FImpacts[i].Update(DeltaTime);
end;


end.
