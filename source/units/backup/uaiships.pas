unit uAiShips;
{$mode ObjFPC}{$H+}
interface
uses
  RayLib, RayMath, Classes, SysUtils, SpaceEngine, uSpaceShip, DigestMath, Math;
const
  AI_INPUT_STEP      = 0.2;
  AI_SCAN_RANGE      = 250.0;
  AI_LOSS_RANGE      = 350.0;
  AI_ATTACK_RANGE    = 150.0;
  AI_SHOOT_RANGE     = 130.0;
  AI_MIN_SHOOT       = 3.0;
  AI_CLOSE_RANGE     = 30.0;
  AI_RETREAT_HEALTH  = 25.0;
  AI_FLEE_RANGE      = 350.0;
  AVOID_RADIUS       = 60.0;
  AVOID_CONE_DEG     = 70.0;
  AVOID_STRENGTH     = 2.0;
  SHOOT_ALIGN_ELITE  = 3.0;
  SHOOT_ALIGN_NOOB   = 15.0;
  LASER_SPEED        = 70.0;
type
  TAiState = (asPatrol, asAttack, asFlee, asReturn);
  TAttackPhase = (apApproach, apFlyBy, apReturn, apRetreat);
  TVector3Array = array of TVector3;

  TAiShip = class(TSpaceShip)
  private
    FAiState: TAiState;
    FTarget: TSpaceActor;
    FAttackTimer: Single;
    FProvoked: Boolean;
    FPatrolPoints: TVector3Array;
    FCurrentPointIndex: Integer;
    FPatrolRadius: Single;
    FPatrolAngle: Single;
    FDesiredForward: Single;
    FDesiredRight: Single;
    FDesiredUp: Single;
    FAIShootDelay: Single;
    FShootAlignmentThreshold: Single;
    FLastShotTime: Single;
    FAttackPhase: TAttackPhase;
    FFlyByTarget: TVector3;
    FVerticalDir: Single;
    FFlankDirection: Integer;
    FAggressor: TSpaceActor;
    FFrustation: Single;
    procedure FindTarget;
    procedure AvoidObstacles;
    procedure UpdatePatrol(DeltaTime: Single);
    procedure UpdateAttack(DeltaTime: Single);
    procedure UpdateFlee(DeltaTime: Single);
    procedure UpdateReturn(DeltaTime: Single);
    procedure ApplyControls;
    function IsAlignedToTarget(const TargetPos: TVector3; ThresholdDeg: Single): Boolean;
    function IsLosingCombat: Boolean;
    function FindNearestStation: TSpaceActor;
  public
    constructor Create(const AParent: TSpaceEngine; ShipClass_: TShipClass); reintroduce;
    procedure Update(const DeltaTime: Single); override;
    procedure OnCollision(const Actor: TSpaceActor); override;
    procedure AddPatrolPoint(const P: TVector3);
    procedure ClearPatrolPoints;
    property CurrentPatrolIndex: Integer read FCurrentPointIndex write FCurrentPointIndex;
    property PatrolPoints: TVector3Array read FPatrolPoints write FPatrolPoints;
  end;

implementation
uses uStation, uLaser;

constructor TAiShip.Create(const AParent: TSpaceEngine; ShipClass_: TShipClass);
begin
  inherited Create(AParent, ShipClass_);
  if MaxSpeed < 1 then MaxSpeed := 25.0;
  TurnRate := 140;
  TurnResponse := 5;
  ThrottleResponse := 5;
  AlignToHorizon := True;
  DoCollision := True;
  EnergyTrail := 60.0;
  if TrailColor.a = 0 then
    TrailColor := ColorCreate(255, 180, 50, 255);
  FAiState := asPatrol;
  FTarget := nil;
  FAttackTimer := 0;
  FProvoked := False;
  FCurrentPointIndex := 0;
  SetLength(FPatrolPoints, 0);
  FPatrolRadius := 30 + Random(25);
  FPatrolAngle := Random * 2 * PI;
  FDesiredForward := 0;
  FDesiredRight := 0;
  FDesiredUp := 0;
  FLastShotTime := 0;
  FAttackPhase := apApproach;
  FFlyByTarget := Vector3Zero();
  FVerticalDir := 1.0;
  FAggressor := nil;
  FFrustation := 0;
  case ShipRaiting of
    Elite:        begin FAIShootDelay := 0.25; FShootAlignmentThreshold := SHOOT_ALIGN_ELITE;  end;
    Deadly:       begin FAIShootDelay := 0.30; FShootAlignmentThreshold := 4.0; end;
    Dangerous:    begin FAIShootDelay := 0.35; FShootAlignmentThreshold := 5.0; end;
    Competent:    begin FAIShootDelay := 0.40; FShootAlignmentThreshold := 7.0; end;
    AboveAverage: begin FAIShootDelay := 0.50; FShootAlignmentThreshold := 10.0; end;
    else          begin FAIShootDelay := 0.60; FShootAlignmentThreshold := SHOOT_ALIGN_NOOB; end;
  end;
end;

procedure TAiShip.AddPatrolPoint(const P: TVector3);
begin
  SetLength(FPatrolPoints, Length(FPatrolPoints) + 1);
  FPatrolPoints[High(FPatrolPoints)] := P;
end;

procedure TAiShip.ClearPatrolPoints;
begin
  FPatrolPoints := nil;
  FCurrentPointIndex := 0;
end;

procedure TAiShip.FindTarget;
var
  i: Integer;
  actor: TSpaceActor;
  dist, bestDist: Single;
  bestTarget: TSpaceActor;
begin
  bestTarget := nil;
  bestDist := AI_SCAN_RANGE;
  if Engine = nil then Exit;
  for i := 0 to Engine.Count - 1 do
  begin
    actor := Engine.Items[i];
    if (actor = nil) or (actor = Self) or actor.IsDead then Continue;
    case ShipType of
      Pirate:
        if (actor.ShipType <> Pirate) and (actor.ShipType <> Station) then
        begin
          dist := Vector3Distance(Position, actor.Position);
          if dist < bestDist then begin bestDist := dist; bestTarget := actor; end;
        end;
      Police:
        if (actor.ShipType = Pirate) or (actor.ShipType = Wanted) then
        begin
          dist := Vector3Distance(Position, actor.Position);
          if dist < bestDist then begin bestDist := dist; bestTarget := actor; end;
        end;
      Traider:
        if FProvoked and (actor.ShipType <> Station) and (actor <> Self) then
        begin
          dist := Vector3Distance(Position, actor.Position);
          if (dist < bestDist) and (dist < 100) then begin bestDist := dist; bestTarget := actor; end;
        end;
      Enemy:
        if (actor.ShipType <> Station) and (actor <> Self) then
        begin
          dist := Vector3Distance(Position, actor.Position);
          if dist < bestDist then begin bestDist := dist; bestTarget := actor; end;
        end;
    end;
  end;
  if bestTarget <> nil then
  begin
    FTarget := bestTarget;
    FAiState := asAttack;
    FAttackPhase := apApproach;
    FAttackTimer := 0;
    if Random < 0.5 then FVerticalDir := 1.0 else FVerticalDir := -1.0;
  end;
end;

function TAiShip.IsLosingCombat: Boolean;
begin
  Result := False;
  if HullHealth <= 0 then begin Result := True; Exit; end;
  if (ShieldHealth + HullHealth) < (SHIELD_MAX_HEALTH + HULL_MAX_HEALTH) * 0.25 then
    Result := True;
end;

function TAiShip.FindNearestStation: TSpaceActor;
var
  i: Integer;
  dist, bestDist: Single;
begin
  Result := nil;
  bestDist := 100000.0;
  if Engine = nil then Exit;
  for i := 0 to Engine.Count - 1 do
  begin
    if Engine.Items[i] is TSpaceStation then
    begin
      dist := Vector3Distance(Position, Engine.Items[i].Position);
      if dist < bestDist then begin bestDist := dist; Result := Engine.Items[i]; end;
    end;
  end;
end;

procedure TAiShip.AvoidObstacles;
var
  i: Integer;
  actor: TSpaceActor;
  toObj, forwardVec, rightVec, upVec, steerDir: TVector3;
  dist, dot, strength: Single;
begin
  forwardVec := GetForward();
  rightVec := GetRight();
  upVec := GetUp();
  if Engine = nil then Exit;
  for i := 0 to Engine.Count - 1 do
  begin
    actor := Engine.Items[i];
    if (actor = nil) or (actor = Self) or (actor = FTarget) or actor.IsDead then Continue;
    toObj := Vector3Subtract(actor.Position, Position);
    dist := Vector3Length(toObj);
    if dist > AVOID_RADIUS then Continue;
    if dist < 0.1 then Continue;
    toObj := Vector3Normalize(toObj);
    dot := Vector3DotProduct(forwardVec, toObj);
    if dot > Cos(AVOID_CONE_DEG * DEG2RAD) then
    begin
      strength := (1.0 - (dist / AVOID_RADIUS)) * AVOID_STRENGTH;
      steerDir := Vector3Subtract(toObj, Vector3Scale(forwardVec, dot));
      if Vector3Length(steerDir) > 0.01 then
        steerDir := Vector3Normalize(steerDir)
      else
        steerDir := rightVec;
      FDesiredRight := FDesiredRight + Vector3DotProduct(steerDir, rightVec) * strength * 0.4;
      FDesiredUp    := FDesiredUp    + Vector3DotProduct(steerDir, upVec)    * strength * 0.4;
      FDesiredForward := FDesiredForward * (1.0 - strength * 0.5);
    end;
  end;
end;

function TAiShip.IsAlignedToTarget(const TargetPos: TVector3; ThresholdDeg: Single): Boolean;
var
  toTarget, forwardVec: TVector3;
  angle: Single;
begin
  toTarget := Vector3Normalize(Vector3Subtract(TargetPos, Position));
  forwardVec := GetForward();
  angle := ArcCos(Clamp(Vector3DotProduct(forwardVec, toTarget), -1.0, 1.0)) * RAD2DEG;
  Result := (angle < ThresholdDeg);
end;

procedure TAiShip.ApplyControls;
begin
  FDesiredForward := Clamp(FDesiredForward, -1.0, 1.0);
  FDesiredRight   := Clamp(FDesiredRight, -1.0, 1.0);
  FDesiredUp      := Clamp(FDesiredUp, -1.0, 1.0);
  InputForward := FDesiredForward * AI_INPUT_STEP;
  InputLeft := FDesiredRight * AI_INPUT_STEP;
  InputUp := FDesiredUp * AI_INPUT_STEP;
  InputRollRight := FDesiredRight * AI_INPUT_STEP * 0.4;
  InputPitchDown := 0;
  InputYawLeft := 0;
end;

procedure TAiShip.UpdatePatrol(DeltaTime: Single);
var
  targetPoint, toPoint: TVector3;
  dist: Single;
begin
  AlignToHorizon := True;
  FindTarget;
  if FAiState = asAttack then Exit;
  if Length(FPatrolPoints) = 0 then
  begin
    FPatrolAngle := FPatrolAngle + 0.4 * DeltaTime;
    targetPoint := Vector3Create(
      Position.x + Cos(FPatrolAngle) * FPatrolRadius,
      Position.y + Sin(FPatrolAngle) * FPatrolRadius * 0.3,
      Position.z + Sin(FPatrolAngle) * FPatrolRadius
    );
  end
  else
    targetPoint := FPatrolPoints[FCurrentPointIndex];
  toPoint := Vector3Subtract(targetPoint, Position);
  dist := Vector3Length(toPoint);
  if dist > 12.0 then
  begin
    RotateTowards(targetPoint, TurnRate, DeltaTime);
    FDesiredForward := 0.7;
  end
  else
  begin
    if Length(FPatrolPoints) > 1 then
      FCurrentPointIndex := (FCurrentPointIndex + 1) mod Length(FPatrolPoints)
    else if ShipType <> Traider then
    begin
      FPatrolAngle := FPatrolAngle + 0.8 * DeltaTime;
      targetPoint := Vector3Create(
        FPatrolPoints[0].x + Cos(FPatrolAngle) * 25,
        FPatrolPoints[0].y,
        FPatrolPoints[0].z + Sin(FPatrolAngle) * 25
      );
      RotateTowards(targetPoint, TurnRate, DeltaTime);
    end;
    FDesiredForward := 0.2;
  end;
  FDesiredRight := 0;
  FDesiredUp := 0;
  AvoidObstacles;
  ApplyControls;
end;

procedure TAiShip.UpdateAttack(DeltaTime: Single);
var
  dist, distToLead: Single;
  canShootNow: Boolean;
  predictedTargetPos, VecToTarget, RetreatPoint: TVector3;
  IsTargetBehind, IsFacingTarget: Boolean;
  leadTime: Single;
  relPos: TVector3;
  dRight, dUp, dForward: Single;
  shootThreshold: Single;
  steerMag: Single;
begin
  if (FTarget = nil) or FTarget.IsDead then
  begin
    if ShipType = Traider then FProvoked := False;
    AlignToHorizon := True;
    FAiState := asPatrol;
    Exit;
  end;

  dist := Vector3Distance(Position, FTarget.Position);
  if dist > AI_LOSS_RANGE then
  begin
    if ShipType = Traider then FProvoked := False;
    AlignToHorizon := True;
    FAiState := asPatrol;
    Exit;
  end;

  if IsLosingCombat then
  begin
    FAiState := asFlee;
    FAttackPhase := apApproach;
    Exit;
  end;

  AlignToHorizon := False;

  VecToTarget := Vector3Subtract(FTarget.Position, Position);
  if Vector3LengthSqr(VecToTarget) > 0.001 then
    VecToTarget := Vector3Normalize(VecToTarget)
  else
    VecToTarget := GetForward();

  IsTargetBehind := Vector3DotProduct(GetForward(), VecToTarget) < 0.0;
  IsFacingTarget := Vector3DotProduct(GetForward(), VecToTarget) > 0.5;

  leadTime := dist / LASER_SPEED;
  if leadTime > 2.0 then leadTime := 2.0;
  predictedTargetPos := Vector3Add(FTarget.Position, Vector3Scale(FTarget.GetVelocity, leadTime));
  distToLead := Vector3Distance(Position, predictedTargetPos);

  relPos := Vector3Subtract(predictedTargetPos, Position);
  if Vector3LengthSqr(relPos) > 0.001 then
    relPos := Vector3Normalize(relPos)
  else
    relPos := GetForward();

  dRight   := Vector3DotProduct(relPos, GetRight());
  dUp      := Vector3DotProduct(relPos, GetUp());
  dForward := Vector3DotProduct(relPos, GetForward());

  if IsLaserOverheated and (FAttackPhase <> apRetreat) then
    FAttackPhase := apRetreat;

  InputLeft := 0;
  InputUp := 0;
  InputYawLeft := 0;
  InputRollRight := 0;
  InputPitchDown := 0;

  case FAttackPhase of
    apRetreat:
      begin
        RetreatPoint := Vector3Add(Position, Vector3Scale(Vector3Normalize(Vector3Subtract(Position, FTarget.Position)), 150));
        RotateTowards(RetreatPoint, TurnRate, DeltaTime);
        FDesiredForward := 1.0;
        InputRollRight := Sin(GetTime() * 2.0) * 0.3;
        if not IsLaserOverheated then
        begin
          FAttackPhase := apFlyBy;
          if Random < 0.5 then FVerticalDir := 1.0 else FVerticalDir := -1.0;
          FFlyByTarget := Vector3Add(FTarget.Position, Vector3Scale(GetUp(), 50 * FVerticalDir));
        end;
      end;

    apApproach:
      begin
        if dist > AI_SHOOT_RANGE then
          FDesiredForward := 0.95
        else if dist > AI_CLOSE_RANGE then
          FDesiredForward := 0.7
        else
          FDesiredForward := 0.5;

        steerMag := Abs(dRight);
        if steerMag < 0.004 then steerMag := 0.004;
        InputRollRight := -Sign(dRight) * Sqrt(steerMag / 0.004) * 0.5;
        InputRollRight := Clamp(InputRollRight, -1.0, 1.0);

        steerMag := Abs(dUp);
        if steerMag < 0.004 then steerMag := 0.004;
        InputPitchDown := -Sign(dUp) * Sqrt(steerMag / 0.004) * 0.5;
        InputPitchDown := Clamp(InputPitchDown, -1.0, 1.0);

        if dist < AI_CLOSE_RANGE then
        begin
          FAttackPhase := apFlyBy;
          if Random < 0.5 then FVerticalDir := 1.0 else FVerticalDir := -1.0;
          FFlyByTarget := Vector3Add(FTarget.Position, Vector3Scale(GetUp(), 50 * FVerticalDir));
        end;
      end;

    apFlyBy:
      begin
        RotateTowards(FFlyByTarget, TurnRate, DeltaTime);
        FDesiredForward := 1.0;

        relPos := Vector3Subtract(FFlyByTarget, Position);
        if Vector3LengthSqr(relPos) > 0.001 then
          relPos := Vector3Normalize(relPos);
        dRight := Vector3DotProduct(relPos, GetRight());
        dUp := Vector3DotProduct(relPos, GetUp());

        steerMag := Abs(dRight);
        if steerMag < 0.004 then steerMag := 0.004;
        InputRollRight := -Sign(dRight) * Sqrt(steerMag / 0.004) * 0.5;

        steerMag := Abs(dUp);
        if steerMag < 0.004 then steerMag := 0.004;
        InputPitchDown := -Sign(dUp) * Sqrt(steerMag / 0.004) * 0.5;

        if IsTargetBehind then
          FAttackPhase := apReturn;
      end;

    apReturn:
      begin
        FDesiredForward := 0.8;

        steerMag := Abs(dRight);
        if steerMag < 0.004 then steerMag := 0.004;
        InputRollRight := -Sign(dRight) * Sqrt(steerMag / 0.004) * 0.5;
        InputRollRight := Clamp(InputRollRight, -1.0, 1.0);

        steerMag := Abs(dUp);
        if steerMag < 0.004 then steerMag := 0.004;
        InputPitchDown := -Sign(dUp) * Sqrt(steerMag / 0.004) * 0.5;
        InputPitchDown := Clamp(InputPitchDown, -1.0, 1.0);

        if IsFacingTarget then
          FAttackPhase := apApproach;
      end;
  end;

  shootThreshold := FShootAlignmentThreshold * (0.5 + 0.5 * Min(distToLead / AI_SHOOT_RANGE, 1.0));

  canShootNow := (not IsLaserOverheated) and
                 IsAlignedToTarget(predictedTargetPos, shootThreshold) and
                 (dist < AI_SHOOT_RANGE) and (dist > AI_MIN_SHOOT) and
                 ((GetTime() - FLastShotTime) > FAIShootDelay);
  if canShootNow then
  begin
    Shoot;
    FLastShotTime := GetTime();
  end;

  AvoidObstacles;

  InputForward := FDesiredForward;
end;

  dist := Vector3Distance(Position, FTarget.Position);
  if dist > AI_LOSS_RANGE then
  begin
    if ShipType = Traider then FProvoked := False;
    FAiState := asPatrol;
    Exit;
  end;

  if IsLosingCombat then
  begin
    FAiState := asFlee;
    FAttackPhase := apApproach;
    Exit;
  end;

  VecToTarget := Vector3Subtract(FTarget.Position, Position);
  if Vector3LengthSqr(VecToTarget) > 0.001 then
    VecToTarget := Vector3Normalize(VecToTarget)
  else
    VecToTarget := GetForward();

  IsTargetBehind := Vector3DotProduct(GetForward(), VecToTarget) < 0.0;
  IsFacingTarget := Vector3DotProduct(GetForward(), VecToTarget) > 0.5;

  leadTime := dist / LASER_SPEED;
  if leadTime > 2.0 then leadTime := 2.0;
  predictedTargetPos := Vector3Add(FTarget.Position, Vector3Scale(FTarget.GetVelocity, leadTime));
  distToLead := Vector3Distance(Position, predictedTargetPos);

  relPos := Vector3Subtract(predictedTargetPos, Position);
  if Vector3LengthSqr(relPos) > 0.001 then
    relPos := Vector3Normalize(relPos)
  else
    relPos := GetForward();

  dRight   := Vector3DotProduct(relPos, GetRight());
  dUp      := Vector3DotProduct(relPos, GetUp());
  dForward := Vector3DotProduct(relPos, GetForward());

  if IsLaserOverheated and (FAttackPhase <> apRetreat) then
    FAttackPhase := apRetreat;

  InputLeft := 0;
  InputUp := 0;
  InputYawLeft := 0;

  case FAttackPhase of
    apRetreat:
      begin
        RetreatPoint := Vector3Add(Position, Vector3Scale(Vector3Normalize(Vector3Subtract(Position, FTarget.Position)), 150));
        RotateTowards(RetreatPoint, TurnRate, DeltaTime);
        FDesiredForward := 1.0;
        InputLeft := Sin(GetTime() * 1.5) * 0.3;
        InputUp := Cos(GetTime() * 1.2) * 0.2;
        InputRollRight := Sin(GetTime() * 2.0) * 0.3;
        if not IsLaserOverheated then
        begin
          FAttackPhase := apFlyBy;
          if Random < 0.5 then FVerticalDir := 1.0 else FVerticalDir := -1.0;
          FFlyByTarget := Vector3Add(FTarget.Position, Vector3Scale(GetUp(), 50 * FVerticalDir));
        end;
      end;

    apApproach:
      begin
        if dist > AI_SHOOT_RANGE then
          FDesiredForward := 0.95
        else if dist > AI_CLOSE_RANGE then
          FDesiredForward := 0.7
        else
          FDesiredForward := 0.5;

        rollRate := 2.0;
        pitchRate := 4.0;

        if dRight > 0.004 then
          InputRollRight := -rollRate * Sqrt(dRight / 0.004) * 0.125
        else if dRight < -0.004 then
          InputRollRight := rollRate * Sqrt(Abs(dRight) / 0.004) * 0.125
        else
          InputRollRight := 0;

        if Abs(InputRollRight) < 0.05 then
        begin
          if dUp > 0.004 then
            InputPitchDown := -pitchRate * Sqrt(dUp / 0.004) * 0.125
          else if dUp < -0.004 then
            InputPitchDown := pitchRate * Sqrt(Abs(dUp) / 0.004) * 0.125
          else
            InputPitchDown := 0;
        end
        else
          InputPitchDown := 0;

        InputRollRight := Clamp(InputRollRight, -1.0, 1.0);
        InputPitchDown := Clamp(InputPitchDown, -1.0, 1.0);

        if dist < AI_CLOSE_RANGE then
        begin
          FAttackPhase := apFlyBy;
          if Random < 0.5 then FVerticalDir := 1.0 else FVerticalDir := -1.0;
          FFlyByTarget := Vector3Add(FTarget.Position, Vector3Scale(GetUp(), 50 * FVerticalDir));
        end;
      end;

    apFlyBy:
      begin
        RotateTowards(FFlyByTarget, TurnRate, DeltaTime);
        FDesiredForward := 1.0;

        relPos := Vector3Subtract(FFlyByTarget, Position);
        if Vector3LengthSqr(relPos) > 0.001 then
          relPos := Vector3Normalize(relPos);
        dRight := Vector3DotProduct(relPos, GetRight());
        dUp := Vector3DotProduct(relPos, GetUp());

        if dRight > 0.004 then
          InputRollRight := -2.0 * Sqrt(dRight / 0.004) * 0.125
        else if dRight < -0.004 then
          InputRollRight := 2.0 * Sqrt(Abs(dRight) / 0.004) * 0.125
        else
          InputRollRight := 0;

        if Abs(InputRollRight) < 0.05 then
        begin
          if dUp > 0.004 then
            InputPitchDown := -4.0 * Sqrt(dUp / 0.004) * 0.125
          else if dUp < -0.004 then
            InputPitchDown := 4.0 * Sqrt(Abs(dUp) / 0.004) * 0.125
          else
            InputPitchDown := 0;
        end
        else
          InputPitchDown := 0;

        if IsTargetBehind then
          FAttackPhase := apReturn;
      end;

    apReturn:
      begin
        FDesiredForward := 0.8;

        rollRate := 2.0;
        pitchRate := 4.0;

        if dRight > 0.004 then
          InputRollRight := -rollRate * Sqrt(dRight / 0.004) * 0.125
        else if dRight < -0.004 then
          InputRollRight := rollRate * Sqrt(Abs(dRight) / 0.004) * 0.125
        else
          InputRollRight := 0;

        if Abs(InputRollRight) < 0.05 then
        begin
          if dUp > 0.004 then
            InputPitchDown := -pitchRate * Sqrt(dUp / 0.004) * 0.125
          else if dUp < -0.004 then
            InputPitchDown := pitchRate * Sqrt(Abs(dUp) / 0.004) * 0.125
          else
            InputPitchDown := 0;
        end
        else
          InputPitchDown := 0;

        if IsFacingTarget then
          FAttackPhase := apApproach;
      end;
  end;

  shootThreshold := FShootAlignmentThreshold * (0.5 + 0.5 * Min(distToLead / AI_SHOOT_RANGE, 1.0));

  canShootNow := (not IsLaserOverheated) and
                 IsAlignedToTarget(predictedTargetPos, shootThreshold) and
                 (dist < AI_SHOOT_RANGE) and (dist > AI_MIN_SHOOT) and
                 ((GetTime() - FLastShotTime) > FAIShootDelay);
  if canShootNow then
  begin
    Shoot;
    FLastShotTime := GetTime();
  end;

  AvoidObstacles;

  InputForward := FDesiredForward;
  InputRollRight := Clamp(InputRollRight + Sin(GetTime() * 2.0) * 0.05, -1.0, 1.0);
end;

procedure TAiShip.UpdateFlee(DeltaTime: Single);
var
  dist: Single;
  fleeDir, fleeTarget: TVector3;
  station: TSpaceActor;
begin
  dist := AI_FLEE_RANGE + 1;
  if (FTarget <> nil) and (not FTarget.IsDead) then
    dist := Vector3Distance(Position, FTarget.Position);

  if dist > AI_FLEE_RANGE then
  begin
    FAiState := asPatrol;
    FTarget := nil;
    Exit;
  end;

  station := FindNearestStation;
  if station <> nil then
  begin
    if Vector3Distance(Position, station.Position) < AI_CLOSE_RANGE then
    begin
      FAiState := asReturn;
      Exit;
    end;
    RotateTowards(station.Position, TurnRate, DeltaTime);
  end
  else if (FTarget <> nil) and (not FTarget.IsDead) then
  begin
    fleeDir := Vector3Normalize(Vector3Subtract(Position, FTarget.Position));
    fleeTarget := Vector3Add(Position, Vector3Scale(fleeDir, 200));
    RotateTowards(fleeTarget, TurnRate, DeltaTime);
  end;

  FDesiredForward := 1.0;
  FDesiredRight := Sin(GetTime() * 2.0) * 0.6;
  FDesiredUp := Cos(GetTime() * 1.7) * 0.5;

  if (ShieldHealth + HullHealth) > (SHIELD_MAX_HEALTH + HULL_MAX_HEALTH) * 0.5 then
  begin
    FAiState := asPatrol;
    FTarget := nil;
  end;

  AvoidObstacles;
  ApplyControls;
end;

procedure TAiShip.UpdateReturn(DeltaTime: Single);
var
  base: TSpaceActor;
  toBase: TVector3;
  dist: Single;
begin
  base := FindNearestStation;
  if base <> nil then
  begin
    toBase := Vector3Subtract(base.Position, Position);
    dist := Vector3Length(toBase);
    if dist > 35 then
    begin
      RotateTowards(base.Position, TurnRate, DeltaTime);
      FDesiredForward := 0.85;
    end
    else
    begin
      FPatrolAngle := FPatrolAngle + 0.6 * DeltaTime;
      toBase := Vector3Create(
        base.Position.x + Cos(FPatrolAngle) * 25,
        base.Position.y + 5,
        base.Position.z + Sin(FPatrolAngle) * 25
      );
      RotateTowards(toBase, TurnRate, DeltaTime);
      FDesiredForward := 0.3;
    end;
  end
  else
    FDesiredForward := 0.5;

  if ShieldHealth >= 80.0 then
  begin
    FAiState := asPatrol;
    if ShipType = Traider then FProvoked := False;
  end;

  FDesiredRight := 0; FDesiredUp := 0;
  AvoidObstacles;
  ApplyControls;
end;

procedure TAiShip.Update(const DeltaTime: Single);
begin
  if IsDead or IsDying then
  begin
    InputForward := 0; InputLeft := 0; InputUp := 0; InputRollRight := 0;
    inherited Update(DeltaTime);
    Exit;
  end;
  case FAiState of
    asPatrol:  UpdatePatrol(DeltaTime);
    asAttack:  UpdateAttack(DeltaTime);
    asFlee:    UpdateFlee(DeltaTime);
    asReturn:  UpdateReturn(DeltaTime);
  end;
  inherited Update(DeltaTime);
end;

procedure TAiShip.OnCollision(const Actor: TSpaceActor);
var
  Aggressor: TSpaceActor;
begin
  inherited OnCollision(Actor);
  if Actor = nil then Exit;
  if Actor is TLaser then
    Aggressor := (Actor as TLaser).Shooter
  else if Actor is TSpaceShip then
    Aggressor := Actor
  else
    Aggressor := nil;
  if Aggressor = nil then Exit;

  FAggressor := Aggressor;

  case ShipType of
    Traider:
      if Aggressor.ShipType <> Station then
      begin
        FProvoked := True;
        FTarget := Aggressor;
        FAiState := asAttack;
        FAttackPhase := apApproach;
        FAttackTimer := 0;
      end;
    Pirate:
      if (Aggressor.ShipType <> Pirate) and (Aggressor.ShipType <> Station) then
      begin
        FTarget := Aggressor;
        FAiState := asAttack;
        FAttackPhase := apApproach;
        FAttackTimer := 0;
      end;
    Police:
      if Aggressor.ShipType <> Station then
      begin
        FTarget := Aggressor;
        FAiState := asAttack;
        FAttackPhase := apApproach;
        FAttackTimer := 0;
      end;
    Enemy:
      if Aggressor.ShipType <> Station then
      begin
        FTarget := Aggressor;
        FAiState := asAttack;
        FAttackPhase := apApproach;
        FAttackTimer := 0;
      end;
  end;
end;

end.
