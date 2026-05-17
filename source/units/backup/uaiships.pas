unit uAiShips;
{$mode ObjFPC}{$H+}
interface
uses
  RayLib, RayMath, Classes, SysUtils, SpaceEngine, uSpaceShip, DigestMath, Math;
const
  // === СИНХРОНИЗАЦИЯ С ИГРОКОМ ===
  AI_INPUT_STEP      = 0.2;    // Изменено на 1.0 для полного газа (было 0.15)
  // === ПОВЕДЕНИЕ И ДАЛЬНОСТИ ===
  AI_SCAN_RANGE      = 180.0;
  AI_LOSS_RANGE      = 250.0;
  AI_ATTACK_RANGE    = 110.0;
  AI_CLOSE_RANGE     = 25.0;   // Дистанция начала маневра прохода (FlyBy)
  AI_RETREAT_HEALTH  = 25.0;
  // === ИЗБЕГАНИЕ ПРЕПЯТСТВИЙ ===
  AVOID_RADIUS       = 60.0;
  AVOID_CONE_DEG     = 70.0;
  AVOID_STRENGTH     = 2.0;
  // === СТРЕЛЬБА ===
  SHOOT_ALIGN_ELITE  = 8.0;
  SHOOT_ALIGN_NOOB   = 25.0;
type
  TAiState = (asPatrol, asAttack, asReturn);
  // Фазы атаки для реализации тактики "Boom & Zoom"
  TAttackPhase = (apApproach, apFlyBy, apReturn, apRetreat);
  TVector3Array = array of TVector3;

  { TAiShip - Полностью переписанный ИИ кораблей }
  TAiShip = class(TSpaceShip)
  private
    FAiState: TAiState;
    FTarget: TSpaceActor;
    FAttackTimer: Single;
    FProvoked: Boolean;            // Флаг провокации для торговцев
    FPatrolPoints: TVector3Array;  // Массив точек маршрута
    FCurrentPointIndex: Integer;
    FPatrolRadius: Single;
    FPatrolAngle: Single;
    // Управление (значения от -1 до 1)
    FDesiredForward: Single;
    FDesiredRight: Single;
    FDesiredUp: Single;
    // Стрельба AI
    FAIShootDelay: Single;
    FAILeftShootTimer: Single;
    FShootAlignmentThreshold: Single;
    FLastShotTime: Single;

    // === НОВАЯ ТАКТИКА ===
    FAttackPhase: TAttackPhase;
    FFlyByTarget: TVector3;      // Точка, к которой летим для прохода мимо цели
    FVerticalDir: Single;        // Направление уклонения: 1.0 (вверх) или -1.0 (вниз)

    procedure FindTarget;
    procedure AvoidObstacles;
    procedure UpdatePatrol(DeltaTime: Single);
    procedure UpdateAttack(DeltaTime: Single);
    procedure UpdateReturn(DeltaTime: Single);
    procedure ApplyControls;
    function IsAlignedToTarget(const TargetPos: TVector3; ThresholdDeg: Single): Boolean;
    function FindNearestShip(const ExcludeActor: TSpaceActor): TSpaceActor;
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

{ TAiShip }
constructor TAiShip.Create(const AParent: TSpaceEngine; ShipClass_: TShipClass);
begin
  inherited Create(AParent, ShipClass_);
  // === ФИЗИКА И СИНХРОНИЗАЦИЯ С ИГРОКОМ ===
  if MaxSpeed < 1 then MaxSpeed := 25.0;
  TurnRate := 140;
  TurnResponse := 5;          // Плавный поворот как у игрока
  ThrottleResponse := 5;      // Плавный разгон как у игрока
  AlignToHorizon := True;
  DoCollision := True;
  // === НАСТРОЙКА СВЕЧЕНИЯ (для работы inherited Update) ===
  EnergyTrail := 60.0;        // Яркость следа двигателя
  if TrailColor.a = 0 then    // Если цвет не задан -> оранжевый
    TrailColor := ColorCreate(255, 180, 50, 255);
  // Инициализация AI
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
  FAILeftShootTimer := 0;
  FLastShotTime := 0;

  // === ИНИЦИАЛИЗАЦИЯ ТАКТИКИ ===
  FAttackPhase := apApproach;
  FFlyByTarget := Vector3Zero();
  FVerticalDir := 1.0;

  // Точность и скорострельность по рейтингу
  case ShipRaiting of
    Elite:        begin FAIShootDelay := 0.30; FShootAlignmentThreshold := SHOOT_ALIGN_ELITE;  end;
    Deadly:       begin FAIShootDelay := 0.38; FShootAlignmentThreshold := 11.0; end;
    Dangerous:    begin FAIShootDelay := 0.45; FShootAlignmentThreshold := 14.0; end;
    Competent:    begin FAIShootDelay := 0.52; FShootAlignmentThreshold := 17.0; end;
    AboveAverage: begin FAIShootDelay := 0.60; FShootAlignmentThreshold := 20.0; end;
    else          begin FAIShootDelay := 0.70; FShootAlignmentThreshold := SHOOT_ALIGN_NOOB; end;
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

function TAiShip.FindNearestShip(const ExcludeActor: TSpaceActor): TSpaceActor;
var
  i: Integer;
  actor: TSpaceActor;
  dist, bestDist: Single;
begin
  Result := nil;
  bestDist := 150.0;
  if Engine = nil then Exit;
  for i := 0 to Engine.Count - 1 do
  begin
    actor := Engine.Items[i];
    if (actor = nil) or (actor = Self) or (actor = ExcludeActor) or
       actor.IsDead or (actor.ShipType = Station) then Continue;
    if (actor is TSpaceShip) or (actor is TSpaceActor) then
    begin
      dist := Vector3Distance(Position, actor.Position);
      if dist < bestDist then
      begin
        bestDist := dist;
        Result := actor;
      end;
    end;
  end;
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
          if (dist < bestDist) and (dist < 100) then
          begin
            bestDist := dist;
            bestTarget := actor;
          end;
        end;
    end;
  end;
  if bestTarget <> nil then
  begin
    FTarget := bestTarget;
    FAiState := asAttack;
    FAttackPhase := apApproach; // Сброс фазы при новой цели
    FAttackTimer := 0;
    // Случайный выбор стороны для первого прохода
    if Random < 0.5 then FVerticalDir := 1.0 else FVerticalDir := -1.0;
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
  // Применяем к кораблю с тем же шагом, что у игрока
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
    RotateTowards(targetPoint, TurnRate, DeltaTime); // Используем надежный RotateTowards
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

// === НОВАЯ ТАКТИКА: ПРОХОД НА ПОЛНОЙ СКОРОСТИ (BOOM & ZOOM) ===
procedure TAiShip.UpdateAttack(DeltaTime: Single);
var
  dist: Single;
  canShootNow: Boolean;
  predictedTargetPos: TVector3;
  VecToTarget: TVector3;
  IsTargetBehind: Boolean;
  IsFacingTarget: Boolean;
  RetreatPoint: TVector3;
begin
  if (FTarget = nil) or FTarget.IsDead then
  begin
    if ShipType = Traider then FProvoked := False;
    FAiState := asPatrol;
    Exit;
  end;

  dist := Vector3Distance(Position, FTarget.Position);
  if dist > AI_LOSS_RANGE then
  begin
    if ShipType = Traider then FProvoked := False;
    FAiState := asPatrol;
    Exit;
  end;

  // Если здоровье критическое — уход на базу
  if ShieldHealth < AI_RETREAT_HEALTH then
  begin
    FAiState := asReturn;
    Exit;
  end;

  // === ВЕКТОРНЫЕ РАСЧЕТЫ ===
  VecToTarget := Vector3Subtract(FTarget.Position, Position);
  if Vector3LengthSqr(VecToTarget) > 0.001 then
    VecToTarget := Vector3Normalize(VecToTarget)
  else
    VecToTarget := GetForward();

  // Проверяем, где находится цель: сзади (Dot < 0) или спереди
  IsTargetBehind := Vector3DotProduct(GetForward(), VecToTarget) < 0.0;
  // Проверяем, смотрим ли мы примерно на цель (угол < 60 град)
  IsFacingTarget := Vector3DotProduct(GetForward(), VecToTarget) > 0.5;

  // Упреждение для прицеливания
  predictedTargetPos := Vector3Add(FTarget.Position, Vector3Scale(FTarget.GetVelocity, 0.3));

  // === ПРОВЕРКА ПЕРЕГРЕВА (ПРИОРИТЕТ) ===
  if IsLaserOverheated then
  begin
    FAttackPhase := apRetreat;
  end;

  // === МАШИНА СОСТОЯНИЙ АТАКИ ===
  case FAttackPhase of
    apRetreat:
      begin
        // 🔥 ОТСТУПЛЕНИЕ ПРИ ПЕРЕГРЕВЕ
        // Разворот от цели и полет назад
        // Ищем точку позади корабля, чтобы улететь от цели
        RetreatPoint := Vector3Add(Position, Vector3Scale(Vector3Normalize(Vector3Subtract(Position, FTarget.Position)), 100));
        RotateTowards(RetreatPoint, TurnRate, DeltaTime);

        FDesiredForward := 1.0; // Полный газ назад
        FDesiredRight := 0; FDesiredUp := 0;

        // Если остыли, возобновляем атаку
        if not IsLaserOverheated then
        begin
          FAttackPhase := apApproach;
        end;
      end;

    apApproach:
      begin
        // 🚀 ЗАХОД НА ЦЕЛЬ
        // Летим прямо к цели на полной скорости
        RotateTowards(predictedTargetPos, TurnRate, DeltaTime);

        FDesiredForward := 1.0; // Полный газ!
        FDesiredRight := 0;
        FDesiredUp := 0;

        // Стреляем, если целимся
        if IsAlignedToTarget(predictedTargetPos, FShootAlignmentThreshold) and (dist < 100) then
          Shoot;

        // Если приблизились — переходим к фазе прохода
        if dist < AI_CLOSE_RANGE then
        begin
          FAttackPhase := apFlyBy;
          // Выбираем случайное направление для прохода (вверх или вниз)
          if Random < 0.5 then FVerticalDir := 1.0 else FVerticalDir := -1.0;
          // Цель для маневра: позиция цели + смещение вверх/вниз
          FFlyByTarget := Vector3Add(FTarget.Position, Vector3Scale(GetUp(), 50 * FVerticalDir));
        end;
      end;

    apFlyBy:
      begin
        // 🔄 ПРОХОД (FLYBY)
        // Летим к точке смещения, чтобы описать дугу вокруг цели и пролететь мимо
        // Вращаемся к точке "над" или "под" целью
        RotateTowards(FFlyByTarget, TurnRate, DeltaTime);

        FDesiredForward := 1.0; // Полный газ, не тормозим!
        FDesiredRight := 0;
        FDesiredUp := 0;

        // Если цель оказалась сзади (мы пролетели мимо) — пора разворачиваться
        if IsTargetBehind then
        begin
          FAttackPhase := apReturn;
        end;
      end;

    apReturn:
      begin
        // 🔙 ВОЗВРАТ (РАЗВОРОТ)
        // Цель сзади, разворачиваемся к ней, чтобы зайти на новый круг
        RotateTowards(predictedTargetPos, TurnRate, DeltaTime);

        FDesiredForward := 1.0; // Полный газ даже при развороте!
        FDesiredRight := 0;
        FDesiredUp := 0;

        // Если мы снова смотрим на цель — начинаем атаку
        if IsFacingTarget then
        begin
          FAttackPhase := apApproach;
        end;
      end;
  end;

  // === ДИСЦИПЛИНИРОВАННАЯ СТРЕЛЬБА ===
  // Дополнительная проверка для стрельбы (внутри фазы Approach уже есть, но дублируем для надежности)
  canShootNow := (not IsLaserOverheated) and
                 IsAlignedToTarget(predictedTargetPos, FShootAlignmentThreshold) and
                 (dist < 110) and (dist > 5) and
                 ((GetTime() - FLastShotTime) > FAIShootDelay);

  if canShootNow then
  begin
    Shoot;
    FLastShotTime := GetTime();
  end;

  AvoidObstacles;
  ApplyControls;
end;

procedure TAiShip.UpdateReturn(DeltaTime: Single);
var
  base: TSpaceActor;
  toBase: TVector3;
  dist: Single; i: integer;
begin
  base := nil;
  if Engine <> nil then
  begin
    for i := 0 to Engine.Count - 1 do
    begin
      if Engine.Items[i] is TSpaceStation then
      begin
        base := Engine.Items[i];
        Break;
      end;
    end;
  end;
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
  begin
    FDesiredForward := 0.5;
  end;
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
  end;
end;

end.
