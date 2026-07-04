unit uLaser;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, raylib, raymath, r3d, SpaceEngine, uSpaceShip, math;

type
  TLaserOwner = (loPlayer, loEnemy);

  { TLaser }
  TLaser = class(TSpaceActor)
  private
    FLaserColor: TColorB;
    FOwner: TLaserOwner;
    FDamage: Single;
    FLifetime: Single;
    FMaxLifetime: Single;
    FShooter: TSpaceActor;
    FSpeed: Single;
    FLaserMesh: TR3D_Mesh;
    FLaserMaterial: TR3D_Material;
    FIsHit: Boolean;
    FHitPos: TVector3;
    FStartPos: TVector3;
    FDirection: TVector3;

    procedure OnHit(const HitPos: TVector3; const Target: TSpaceActor);
    procedure SetLaserColor(AValue: TColorB);
    function GetRandomColorVariant(const baseColor: TColorB): TColorB;
  public
    procedure OnCollision(const Actor: TSpaceActor); override;
    constructor Create(const AParent: TSpaceEngine; Owner: TLaserOwner;
                       StartPos: TVector3; Direction: TVector3); reintroduce;
    destructor Destroy; override;
    procedure Update(const DeltaTime: Single); override;
    procedure Render; override;
    property Damage: Single read FDamage write FDamage;
    property Owner: TLaserOwner read FOwner;
    property LaserColor: TColorB read FLaserColor write SetLaserColor;
    property HitPos: TVector3 read FHitPos;
    property Shooter: TSpaceActor read FShooter write FShooter;
  end;

implementation

{ TLaser }

function TLaser.GetRandomColorVariant(const baseColor: TColorB): TColorB;
var
  variation: Integer;
begin
  // Создаем случайный оттенок в диапазоне ±30 от базового цвета
  variation := GetRandomValue(-50, 50);
  Result.r := Byte(Max(0, Min(255, baseColor.r + variation)));

  variation := GetRandomValue(-50, 50);
  Result.g := Byte(Max(0, Min(255, baseColor.g + variation)));

  variation := GetRandomValue(-50, 50);
  Result.b := Byte(Max(0, Min(255, baseColor.b + variation)));

  // Прозрачность оставляем как у базового цвета
  Result.a := baseColor.a;
end;

constructor TLaser.Create(const AParent: TSpaceEngine; Owner: TLaserOwner;
                          StartPos: TVector3; Direction: TVector3);
var
  upVec, rightVec: TVector3;
  rotMatrix: TMatrix;
begin
  inherited Create(AParent);

  FOwner := Owner;
  FDirection := Vector3Normalize(Direction);
  Position := StartPos;
  FStartPos := StartPos;
  ShipType := Unknow;
  Velocity := Vector3Zero();

  FDamage := 10.0;
  FMaxLifetime := 2.0;
  FLifetime := 0;
  FSpeed := 70.0;
  FIsHit := False;

  DoCollision := True;
  IsTrigger := True;
  ColliderType := ctCapsule;


  // Создаем цилиндр (высота 1.0, радиус 0.1)
  FLaserMesh := R3D_GenMeshCylinder(0.1, 0.2,  8);
  FLaserMesh.shadowCastMode := R3D_SHADOW_CAST_DISABLED;

  FLaserMaterial := R3D_GetDefaultMaterial();
  FLaserMaterial.emission.color := FLaserColor;
  FLaserMaterial.emission.energy := 20.0;

  // Правильная ориентация цилиндра
  upVec := FDirection;
  rightVec := Vector3Normalize(Vector3CrossProduct(Vector3Create(0, 1, 0), upVec));

  //if (abs(upVec.y) > 0.99) then
  //  rightVec := Vector3Normalize(Vector3CrossProduct(Vector3Create(1, 0, 0), upVec));

  rotMatrix := MatrixIdentity();
  rotMatrix.m0 := rightVec.x;
  rotMatrix.m1 := rightVec.y;
  rotMatrix.m2 := rightVec.z;
  rotMatrix.m4 := upVec.x;
  rotMatrix.m5 := upVec.y;
  rotMatrix.m6 := upVec.z;
  rotMatrix.m8 := Vector3CrossProduct(rightVec, upVec).x;
  rotMatrix.m9 := Vector3CrossProduct(rightVec, upVec).y;
  rotMatrix.m10 := Vector3CrossProduct(rightVec, upVec).z;

  Rotation := QuaternionFromMatrix(rotMatrix);

  // Капсула лазера покрывает ~2 кадра движения для надёжного детекта
  CapsuleHeight := FSpeed * 0.03;
  CapsuleRadius := 0.3;
  self.CapsuleVector:=cvUp;

  // Лазер в группе 1, коллизится с группой 0 (игроки/корабли)
  CollisionGroups := [1];
  CollideWithGroups := [0];
end;

procedure TLaser.Update(const DeltaTime: Single);
var
  MoveDistance: Single;
begin
  inherited Update(DeltaTime);

  FLifetime := FLifetime + DeltaTime;

  if (FLifetime >= FMaxLifetime) or FIsHit then
  begin
    Self.Dead;
    Exit;
  end;

  if not FIsHit then
  begin
    MoveDistance := FSpeed * DeltaTime;
    Position := Vector3Add(Position, Vector3Scale(FDirection, MoveDistance));
    FLaserMaterial.emission.energy := 15.0 + Sin(GetTime() * 100) * 5.0;
  end;
end;

destructor TLaser.Destroy;
begin
  R3D_UnloadMaterial(FLaserMaterial);
  R3D_UnloadMesh(FLaserMesh);
  inherited Destroy;
end;

procedure TLaser.OnCollision(const Actor: TSpaceActor);
var
  hitPos_: TVector3;
begin
  inherited OnCollision(Actor);

  if (Actor = Self) or (Actor is TLaser) then
    Exit;

  hitPos_ := Vector3Scale(Vector3Add(Position, Actor.Position), 0.5);
  FLifetime := FMaxLifetime;
  OnHit(hitPos_, Actor);
end;

procedure TLaser.OnHit(const HitPos: TVector3; const Target: TSpaceActor);
var
  hitNormal: TVector3;
  brightColor: TColorB;
  r, g, b: Byte;
begin
  if FIsHit then Exit;
  FIsHit := True;
  FHitPos := HitPos;

  hitNormal := Vector3Negate(FDirection);

  if Target is TSpaceShip then
  begin
    r := FLaserColor.r;
    g := FLaserColor.g;
    b := FLaserColor.b;

    // Яркая вспышка в центре — мелкие быстрые частицы
    brightColor := ColorCreate(
      Min(r + 80, 255),
      Min(g + 80, 255),
      Min(b + 80, 255), 255);

    (Target as TSpaceShip).SpawnImpact(HitPos, hitNormal, brightColor, 10.0, 1.8, 0.4);

    // Медленные крупные искры — «мусор»
    (Target as TSpaceShip).SpawnImpact(HitPos, hitNormal, FLaserColor, 8.0, 0.6, 1.8);
  end;
  Dead;
end;

procedure TLaser.SetLaserColor(AValue: TColorB);
begin
  if FLaserColor = AValue then Exit;
  FLaserColor := AValue;
  FLaserMaterial.emission.color := AValue;
end;

procedure TLaser.Render;
var
  transform: TMatrix;
  scaleMatrix: TMatrix;
  rotMatrix: TMatrix;
begin
  if not FIsHit and (FLifetime < FMaxLifetime) then
  begin
    rotMatrix := QuaternionToMatrix(Rotation);
    scaleMatrix := MatrixScale(0.15, 1.5, 0.15);
    transform := MatrixMultiply(scaleMatrix, rotMatrix);
    transform := MatrixMultiply(transform, MatrixTranslate(Position.x, Position.y, Position.z));
    R3D_DrawMeshPro(FLaserMesh, FLaserMaterial, transform);
  end;
end;

end.
