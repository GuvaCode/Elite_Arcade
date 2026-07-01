unit uMissle;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, RayLib, RayMath, SpaceEngine, uSpaceShip, DigestMath, Math;

type
  TMissile = class(TSpaceShip)
  private
    FTarget: TSpaceActor;
    FSpeed: Single;
    FDamage: Single;
    FLifeTime: Single;
    FLastTargetPos: TVector3;
    FPredictionFactor: Single;
    FLastPredictionUpdate: Single;
    FTargetVelocitySmooth: TVector3;
    FAcquisitionTimer: Single;
    FMaxTurnRate: Single;
    FArmedDistance: Single;
    procedure UpdateGuidance(DeltaTime: Single);
    function CalculateLeadPoint(const DeltaTime: Single): TVector3;
  public
    constructor Create(const AParent: TSpaceEngine; const APosition: TVector3;
                       const ATarget: TSpaceActor; const ADirection: TVector3;
                       ADamage: Single = 50.0; ASpeed: Single = 1.0);
    procedure Update(const DeltaTime: Single); override;
    procedure Render; override;
    procedure OnCollision(const Actor: TSpaceActor); override;
  end;

implementation

uses uLaser;

{ TMissile }

constructor TMissile.Create(const AParent: TSpaceEngine; const APosition: TVector3;
                           const ATarget: TSpaceActor; const ADirection: TVector3;
                           ADamage: Single = 50.0; ASpeed: Single = 1.0);
begin
  inherited Create(AParent, scMissle);
  FTarget := ATarget;
  FSpeed := ASpeed;
  FDamage := ADamage;
  FLifeTime := 15.0;
  FLastTargetPos := APosition;
  FPredictionFactor := 0.25;
  FLastPredictionUpdate := 0;
  FTargetVelocitySmooth := Vector3Zero();
  FAcquisitionTimer := 0.3;
  FMaxTurnRate := 220.0;
  FArmedDistance := 2.0;
  TrailColor := RED;
  LaserColor := RED;
  Position := APosition;
  MaxSpeed := ASpeed;
  DoCollision := True;
  AlignToHorizon := False;
  Velocity := Vector3Scale(ADirection, FSpeed * 0.3);
  RotationToVector(Vector3Add(Position, ADirection), False, 1.0);
  TurnRate := 200;
  TurnResponse := 12;
  ThrottleResponse := 25;
  InputForward := 0;
  InputLeft := 0;
  InputUp := 0;
  InputYawLeft := 0;
  InputPitchDown := 0;
  InputRollRight := 0;
end;

function TMissile.CalculateLeadPoint(const DeltaTime: Single): TVector3;
var
  targetPos, targetVel, toTarget, missileForward: TVector3;
  dist, missileSpeed, closingSpeed, leadTime: Single;
  predictedPos: TVector3;
begin
  if (FTarget = nil) or FTarget.IsDead then
  begin
    Result := Position;
    Exit;
  end;
  targetPos := FTarget.Position;
  targetVel := FTarget.GetVelocity;
  toTarget := Vector3Subtract(targetPos, Position);
  dist := Vector3Length(toTarget);
  missileSpeed := Vector3Length(Velocity);
  if missileSpeed < 1.0 then
    missileSpeed := FSpeed;
  closingSpeed := Vector3DotProduct(
    Vector3Normalize(toTarget),
    Vector3Subtract(Vector3Scale(Vector3Normalize(Velocity), missileSpeed), targetVel)
  );
  if closingSpeed < 0.1 then
    closingSpeed := missileSpeed * 0.5;
  leadTime := dist / closingSpeed;
  leadTime := Clamp(leadTime, 0.05, 2.0);
  predictedPos := Vector3Add(targetPos, Vector3Scale(targetVel, leadTime));
  Result := predictedPos;
end;

procedure TMissile.UpdateGuidance(DeltaTime: Single);
var
  predictedPos, toTarget, crossDir: TVector3;
  dist, turnIntensity, speedFactor: Single;
  targetVel: TVector3;
  desiredForward: Single;
  currentSpeed: Single;
begin
  if (FTarget = nil) or FTarget.IsDead then
  begin
    Dead;
    Exit;
  end;
  targetVel := FTarget.GetVelocity;
  FTargetVelocitySmooth := SmoothDamp(FTargetVelocitySmooth, targetVel, 5.0, DeltaTime);
  FLastTargetPos := FTarget.Position;
  predictedPos := CalculateLeadPoint(DeltaTime);
  dist := Vector3Distance(Position, predictedPos);
  currentSpeed := Vector3Length(Velocity);
  if currentSpeed < 1.0 then
    currentSpeed := FSpeed * 0.5;
  speedFactor := currentSpeed / Max(FSpeed, 1.0);
  if dist > 20 then
    turnIntensity := 0.18 * speedFactor
  else if dist > 8 then
    turnIntensity := 0.15 * speedFactor
  else if dist > 3 then
    turnIntensity := 0.25
  else
    turnIntensity := 0.35;
  if dist < 15 then
  begin
    toTarget := Vector3Normalize(Vector3Subtract(FTarget.Position, Position));
    crossDir := Vector3CrossProduct(GetForward, toTarget);
    if Vector3Length(crossDir) > 0.05 then
    begin
      crossDir := Vector3Normalize(crossDir);
      predictedPos := Vector3Add(predictedPos,
        Vector3Scale(crossDir, 2.0));
    end;
  end;
  RotationToVector(predictedPos, False, turnIntensity);
  if FAcquisitionTimer > 0 then
  begin
    FAcquisitionTimer := FAcquisitionTimer - DeltaTime;
    desiredForward := 0.3;
  end
  else
    desiredForward := 1.0;
  InputForward := SmoothDamp(InputForward, desiredForward, ThrottleResponse, DeltaTime);
  InputForward := Clamp(InputForward, 0, 1.0);
  InputLeft := 0;
  InputUp := 0;
  InputYawLeft := 0;
  InputPitchDown := 0;
  InputRollRight := 0;
end;

procedure TMissile.Update(const DeltaTime: Single);
var
  DistanceToTarget: Single;
begin
  inherited Update(DeltaTime);
  FLifeTime := FLifeTime - DeltaTime;
  EnergyTrail := 30;
  if FLifeTime <= 0 then
  begin
    Dead;
    Exit;
  end;
  if (FTarget = nil) or (FTarget.IsDead) then
  begin
    Dead;
    Exit;
  end;
  UpdateGuidance(DeltaTime);
  DistanceToTarget := Vector3Distance(Position, FTarget.Position);
  if DistanceToTarget < 0.15 then
  begin
    if FTarget is TSpaceShip then
      TSpaceShip(FTarget).ApplyDamage(FDamage, Self);
    Dead;
    Exit;
  end;
  if DistanceToTarget < 1.0 then
  begin
    FLifeTime := FLifeTime - DeltaTime * 2.0;
  end;
end;

procedure TMissile.Render;
begin
  inherited Render;
end;

procedure TMissile.OnCollision(const Actor: TSpaceActor);
var
  dist: Single;
begin
  if Actor is TLaser then Exit;
  if Actor = FTarget then
  begin
    dist := Vector3Distance(Position, FTarget.Position);
    if dist < FArmedDistance then
    begin
      if Actor is TSpaceShip then
        TSpaceShip(Actor).ApplyDamage(FDamage, Self);
      Dead;
      Exit;
    end
    else
      Exit;
  end;
  if (Actor <> Self) then
  begin
    if (Actor is TSpaceShip) and (Actor <> FTarget) then
    begin
      dist := Vector3Distance(Position, Actor.Position);
      if dist < 0.5 then
      begin
        TSpaceShip(Actor).ApplyDamage(FDamage * 0.3, Self);
        Dead;
        Exit;
      end;
    end;
    Dead;
  end;
end;

end.
