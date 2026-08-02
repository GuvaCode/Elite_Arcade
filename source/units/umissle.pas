unit uMissle;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, RayLib, RayMath, SpaceEngine, uSpaceShip, DigestMath, Math;

const
  MAX_MISSILE_PYLONS = 4;
  MISSILE_LIFETIME = 40.0;
  MISSILE_SPEED = 55.0;
 // MISSILE_CRUISE_SPEED = 0.01;
  MISSILE_DAMAGE = 50.0;
  MISSILE_ACQUISITION_TIME = 1.5;
  MISSILE_ARMED_DISTANCE = 2.0;

type
  TMissileStatus = (msSafe, msArmed, msTargetLocked);

  TMissile = class(TSpaceShip)
  private
    FTarget: TSpaceActor;
    FLifeTime: Single;
    FAcquisitionTimer: Single;
    FArmedDistance: Single;
    FIsHoming: Boolean;
    procedure UpdateGuidance(DeltaTime: Single);
  public
    constructor Create(const AParent: TSpaceEngine; const APosition: TVector3;
                       const ATarget: TSpaceActor; const ADirection: TVector3);
    procedure Update(const DeltaTime: Single); override;
    procedure Render; override;
    procedure OnCollision(const Actor: TSpaceActor); override;
    property Target: TSpaceActor read FTarget;
  end;

  TMissilePylon = record
    HasMissile: Boolean;
    IsHardened: Boolean;
  end;

  TMissileManager = class
  private
    FPylons: array[0..MAX_MISSILE_PYLONS - 1] of TMissilePylon;
    FActivePylon: Integer;
    FMissileStatus: TMissileStatus;
    FTarget: TSpaceActor;
    FPylonCount: Integer;
  public
    constructor Create(APylonCount: Integer = MAX_MISSILE_PYLONS);
    procedure Update(DeltaTime: Single);
    procedure SyncFromPlayer(MissileCount, HardenedCount: Integer);
    function AddMissile(IsHardened: Boolean = False): Boolean;
    function RemoveMissile(Index: Integer): Boolean;
    procedure SelectNextPylon;
    procedure SelectPrevPylon;
    procedure ArmMissile;
    procedure DisarmMissile;
    procedure LockTarget(ATarget: TSpaceActor);
    procedure ClearTarget;
    function GetActivePylon: Integer;
    function GetMissileCount: Integer;
    function GetStatus: TMissileStatus;
    function HasMissiles: Boolean;
    function CanFire: Boolean;
    property Target: TSpaceActor read FTarget;
    property PylonCount: Integer read FPylonCount;
    property ActivePylon: Integer read FActivePylon;
  end;

implementation

{ TMissile }

constructor TMissile.Create(const AParent: TSpaceEngine; const APosition: TVector3;
                           const ATarget: TSpaceActor; const ADirection: TVector3);
begin
  inherited Create(AParent, scMissle);
  FTarget := ATarget;
  FLifeTime := MISSILE_LIFETIME;
  FAcquisitionTimer := MISSILE_ACQUISITION_TIME;
  FArmedDistance := MISSILE_ARMED_DISTANCE;
  FIsHoming := True;

  LoadModelFromFile('data/models/ships/missle.glb');
  EngineIndex := 0;


  TrailColor := ORANGE;
  if Model.materialCount > EngineIndex then
  begin
    Model.materials[EngineIndex].emission.color := ORANGE;
    Model.materials[EngineIndex].emission.energy := 5.0;
  end;

  Position := APosition;
  MaxSpeed := MISSILE_SPEED;
  DoCollision := True;
  Visible := True;
  AlignToHorizon := False;
end;

procedure TMissile.UpdateGuidance(DeltaTime: Single);
var
  toTarget, forward_, right_, up_: TVector3;
  dRight, dUp, dForward, angle, dist: Single;
begin
  if (FTarget = nil) or FTarget.IsDead then
  begin
    Dead;
    Exit;
  end;

  if FAcquisitionTimer > 0 then
  begin
    FAcquisitionTimer := FAcquisitionTimer - DeltaTime;
    InputForward := 1.0;
    InputYawLeft := 0;
    InputPitchDown := 0;
    InputLeft := 0;
    InputUp := 0;
    InputRollRight := 0;
    Exit;
  end;

  toTarget := Vector3Subtract(FTarget.Position, Position);
  dist := Vector3Length(toTarget);
  if dist < 0.001 then Exit;
  toTarget := Vector3Scale(toTarget, 1.0 / dist);

  forward_ := GetForward();
  right_ := GetRight();
  up_ := GetUp();

  dForward := Vector3DotProduct(toTarget, forward_);
  dRight   := Vector3DotProduct(toTarget, right_);
  dUp      := Vector3DotProduct(toTarget, up_);

  // Yaw
  angle := ArcSin(Clamp(dRight, -1.0, 1.0));
  InputYawLeft := Clamp(-angle / (30.0 * DEG2RAD), -1.0, 1.0);

  // Pitch
  angle := ArcSin(Clamp(dUp, -1.0, 1.0));
  InputPitchDown := Clamp(-angle / (30.0 * DEG2RAD) * 0.6, -1.0, 1.0);

  // Throttle
  if dForward > 0.7 then
    InputForward := 0.9
  else if dForward > 0.0 then
    InputForward := 0.3 + 0.6 * dForward
  else
    InputForward := 0.15;

  InputForward := InputForward * 0.1;

  InputLeft := 0;
  InputUp := 0;
  InputRollRight := 0;
end;

procedure TMissile.Update(const DeltaTime: Single);
var
  DistanceToTarget: Single;
begin
  FLifeTime := FLifeTime - DeltaTime;

  if FLifeTime <= 0 then
  begin
    Dead;
    Exit;
  end;

  if (FTarget = nil) or FTarget.IsDead then
  begin
    Dead;
    Exit;
  end;

  if FIsHoming then
    UpdateGuidance(DeltaTime);

  inherited Update(DeltaTime);

  DistanceToTarget := Vector3Distance(Position, FTarget.Position);

  if DistanceToTarget < 0.15 then
  begin
    if FTarget is TSpaceShip then
      TSpaceShip(FTarget).ApplyDamage(MISSILE_DAMAGE, Self);
    Dead;
    Exit;
  end;
end;

procedure TMissile.Render;
begin
  if not Visible then Exit;
  inherited Render;
end;

procedure TMissile.OnCollision(const Actor: TSpaceActor);
var
  dist: Single;
begin
  if Actor = Self then Exit;

  if Actor = FTarget then
  begin
    dist := Vector3Distance(Position, FTarget.Position);
    if dist < FArmedDistance then
    begin
      if FTarget is TSpaceShip then
        TSpaceShip(FTarget).ApplyDamage(MISSILE_DAMAGE, Self);
      Dead;
      Exit;
    end
    else
      Exit;
  end;

  if (Actor <> Self) and (Actor <> FTarget) then
  begin
    dist := Vector3Distance(Position, Actor.Position);
    if dist < 0.5 then
    begin
      if Actor is TSpaceShip then
        TSpaceShip(Actor).ApplyDamage(MISSILE_DAMAGE * 0.3, Self);
      Dead;
      Exit;
    end;
  end;
  Dead;
end;

{ TMissileManager }

constructor TMissileManager.Create(APylonCount: Integer = MAX_MISSILE_PYLONS);
var
  I: Integer;
begin
  inherited Create;
  FPylonCount := APylonCount;
  if FPylonCount > MAX_MISSILE_PYLONS then
    FPylonCount := MAX_MISSILE_PYLONS;
  for I := 0 to FPylonCount - 1 do
  begin
    FPylons[I].HasMissile := False;
    FPylons[I].IsHardened := False;
  end;
  FActivePylon := 0;
  FMissileStatus := msSafe;
  FTarget := nil;
end;

procedure TMissileManager.Update(DeltaTime: Single);
begin
  if (FTarget <> nil) and FTarget.IsDead then
  begin
    FTarget := nil;
    if FMissileStatus = msTargetLocked then
      FMissileStatus := msArmed;
  end;

  if (FActivePylon >= 0) and (FActivePylon < FPylonCount) then
    if not FPylons[FActivePylon].HasMissile then
      if FMissileStatus <> msSafe then
        FMissileStatus := msSafe;
end;

procedure TMissileManager.SyncFromPlayer(MissileCount, HardenedCount: Integer);
var
  I, NeedHardened: Integer;
begin
  NeedHardened := HardenedCount;

  for I := 0 to FPylonCount - 1 do
  begin
    if I < MissileCount then
    begin
      if not FPylons[I].HasMissile then
      begin
        FPylons[I].HasMissile := True;
        if NeedHardened > 0 then
        begin
          FPylons[I].IsHardened := True;
          Dec(NeedHardened);
        end
        else
          FPylons[I].IsHardened := False;
      end;
    end
    else
    begin
      FPylons[I].HasMissile := False;
      FPylons[I].IsHardened := False;
    end;
  end;

  if (FActivePylon >= 0) and (FActivePylon < FPylonCount) then
    if not FPylons[FActivePylon].HasMissile then
      for I := 0 to FPylonCount - 1 do
        if FPylons[I].HasMissile then
        begin
          FActivePylon := I;
          Break;
        end;
end;

function TMissileManager.AddMissile(IsHardened: Boolean): Boolean;
var
  I: Integer;
begin
  Result := False;
  for I := 0 to FPylonCount - 1 do
    if not FPylons[I].HasMissile then
    begin
      FPylons[I].HasMissile := True;
      FPylons[I].IsHardened := IsHardened;
      Result := True;
      Exit;
    end;
end;

function TMissileManager.RemoveMissile(Index: Integer): Boolean;
begin
  Result := False;
  if (Index < 0) or (Index >= FPylonCount) then Exit;
  if not FPylons[Index].HasMissile then Exit;
  FPylons[Index].HasMissile := False;
  FPylons[Index].IsHardened := False;
  Result := True;
end;

procedure TMissileManager.SelectNextPylon;
var
  I, StartPylon: Integer;
begin
  StartPylon := FActivePylon;
  for I := 1 to FPylonCount do
  begin
    FActivePylon := (StartPylon + I) mod FPylonCount;
    if FPylons[FActivePylon].HasMissile then
    begin
      if (FMissileStatus = msTargetLocked) and (FTarget = nil) then
        FMissileStatus := msArmed
      else if FMissileStatus <> msTargetLocked then
        FMissileStatus := msArmed;
      Exit;
    end;
  end;
  FMissileStatus := msSafe;
end;

procedure TMissileManager.SelectPrevPylon;
var
  I, StartPylon: Integer;
begin
  StartPylon := FActivePylon;
  for I := 1 to FPylonCount do
  begin
    FActivePylon := (StartPylon - 1 + FPylonCount) mod FPylonCount;
    if FPylons[FActivePylon].HasMissile then
    begin
      if (FMissileStatus = msTargetLocked) and (FTarget = nil) then
        FMissileStatus := msArmed
      else if FMissileStatus <> msTargetLocked then
        FMissileStatus := msArmed;
      Exit;
    end;
  end;
  FMissileStatus := msSafe;
end;

procedure TMissileManager.ArmMissile;
begin
  if HasMissiles and (FMissileStatus = msSafe) then
    FMissileStatus := msArmed;
end;

procedure TMissileManager.DisarmMissile;
begin
  FMissileStatus := msSafe;
  FTarget := nil;
end;

procedure TMissileManager.LockTarget(ATarget: TSpaceActor);
begin
  if (ATarget = nil) or ATarget.IsDead or not HasMissiles then
  begin
    ClearTarget;
    Exit;
  end;
  FTarget := ATarget;
  FMissileStatus := msTargetLocked;
end;

procedure TMissileManager.ClearTarget;
begin
  FTarget := nil;
  if HasMissiles then
    FMissileStatus := msArmed
  else
    FMissileStatus := msSafe;
end;

function TMissileManager.GetActivePylon: Integer;
begin
  Result := FActivePylon;
end;

function TMissileManager.GetMissileCount: Integer;
var
  I, Count: Integer;
begin
  Count := 0;
  for I := 0 to FPylonCount - 1 do
    if FPylons[I].HasMissile then
      Inc(Count);
  Result := Count;
end;

function TMissileManager.GetStatus: TMissileStatus;
begin
  Result := FMissileStatus;
end;

function TMissileManager.HasMissiles: Boolean;
var
  I: Integer;
begin
  Result := False;
  for I := 0 to FPylonCount - 1 do
    if FPylons[I].HasMissile then
    begin
      Result := True;
      Exit;
    end;
end;

function TMissileManager.CanFire: Boolean;
begin
  Result := HasMissiles and (FMissileStatus = msTargetLocked) and (FTarget <> nil);
end;

end.
