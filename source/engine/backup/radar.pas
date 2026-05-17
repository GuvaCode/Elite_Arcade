unit Radar;

interface

uses
  SpaceEngine, Math,
  raylib, rayMath;

type
  { TVertex4 - локальные координаты радара }
  TVertex4 = record
    x, y, z, w: Single;
  end;

  { TWorldLabel - метка объекта }
  TWorldLabel = record
    Actor: TSpaceActor;
    Projected: TVertex4;
    Distance: Single;
    HeightDiff: Single;
  end;

  { TRadar - радар в стиле Oolite + индикатор планеты }
  TRadar = class
  private
    FEngine: TSpaceEngine;
    FPlayer: TSpaceActor;
    FPlanet: TSpaceActor;       // Основная планета/станция
    FMaxRange: Single;
    FRadarSize: Integer;
    FRadarMargin: Integer;
    FZoomLevel: Integer;
    FRadarColor: TColorB;       // Замена AlertLevel на прямой цвет
    FVisibleObjects: array of TWorldLabel;

    procedure DrawRadarBackground;
    procedure DrawPlanetCompass(cx, cy, radius: Integer; right, forward: TVector3; radarColor: TColorB);
    function GetObjectColor(Objects: TActorType; var IsHostile: Boolean): TColorB;
    function ProjectPoint(relativePos: TVector3; right, forward: TVector3): TVertex4;
    function IsRadarVisibleType(ShipType: TActorType): Boolean;
    procedure DrawRadarPoints;
  public
    constructor Create(AEngine: TSpaceEngine);
    destructor Destroy; override;
    procedure Update(Camera: TSpaceCamera);
    procedure Draw(Camera: TSpaceCamera);
    procedure SetPlayer(AValue: TSpaceActor);
    procedure SetPlanet(AValue: TSpaceActor);

    procedure ZoomIn;
    procedure ZoomOut;
    procedure ResetZoom;
    procedure SetRadarColor(Value: TColorB);

    property Player: TSpaceActor read FPlayer write SetPlayer;
    property Planet: TSpaceActor read FPlanet write SetPlanet;
    property MaxRange: Single read FMaxRange write FMaxRange;
    property RadarSize: Integer read FRadarSize write FRadarSize;
    property RadarMargin: Integer read FRadarMargin write FRadarMargin;
    property ZoomLevel: Integer read FZoomLevel;
    property RadarColor: TColorB read FRadarColor write SetRadarColor;
  end;

implementation

{ TRadar }

constructor TRadar.Create(AEngine: TSpaceEngine);
begin
  inherited Create;
  FEngine := AEngine;
  FPlayer := nil;
  FPlanet := nil;
  FMaxRange := 600;
  FRadarSize := 240;
  FRadarMargin := 20;
  FZoomLevel := 1;
  FRadarColor := ColorCreate(0, 200, 0, 200);  // Default green
  SetLength(FVisibleObjects, 0);
end;

destructor TRadar.Destroy;
begin
  SetLength(FVisibleObjects, 0);
  inherited Destroy;
end;

procedure TRadar.SetPlayer(AValue: TSpaceActor);
begin
  if FPlayer = AValue then Exit;
  FPlayer := AValue;
end;

procedure TRadar.SetPlanet(AValue: TSpaceActor);
begin
  if FPlanet = AValue then Exit;
  FPlanet := AValue;
end;

procedure TRadar.SetRadarColor(Value: TColorB);
begin
  FRadarColor := Value;
end;

procedure TRadar.ZoomIn;
begin
  if FZoomLevel < 4 then
  begin
    Inc(FZoomLevel);
    FMaxRange := 600 * FZoomLevel;
  end;
end;

procedure TRadar.ZoomOut;
begin
  if FZoomLevel > 1 then
  begin
    Dec(FZoomLevel);
    FMaxRange := 600 * FZoomLevel;
  end;
end;

procedure TRadar.ResetZoom;
begin
  FZoomLevel := 1;
  FMaxRange := 600;
end;

{ Ортогональная проекция относительно носа корабля }
function TRadar.ProjectPoint(relativePos: TVector3; right, forward: TVector3): TVertex4;
begin
  Result.x := Vector3DotProduct(relativePos, right);
  Result.y := Vector3DotProduct(relativePos, forward);
  Result.z := 0;
  Result.w := Vector3Length(relativePos);
end;

function TRadar.IsRadarVisibleType(ShipType: TActorType): Boolean;
begin
  Result := ShipType in [Asteroid, Police, Station, Neutral, Traider,
                         Pirate, Container, Enemy, Wanted];
end;

procedure TRadar.Update(Camera: TSpaceCamera);
var
  i, objCount: Integer;
  actor: TSpaceActor;
  relativePos, forward, right: TVector3;
  distance: Single;
begin
  if (FPlayer = nil) or (FEngine = nil) then Exit;

  forward := Vector3Subtract(Camera.Camera.target, Camera.Camera.position);
  forward := Vector3Normalize(forward);
  right   := Vector3CrossProduct(forward, Camera.Camera.up);
  right   := Vector3Normalize(right);

  // Авто-поиск планеты/станции, если не назначена
  if FPlanet = nil then
  begin
    for i := 0 to FEngine.Count - 1 do
    begin
      actor := TSpaceActor(FEngine.Items[i]);
      if (actor <> nil) and (actor.ShipType = Station) then
      begin
        FPlanet := actor;
        Break;
      end;
    end;
  end;

  // Первый проход: подсчёт видимых объектов с учётом фильтра
  objCount := 0;
  for i := 0 to FEngine.Count - 1 do
  begin
    actor := TSpaceActor(FEngine.Items[i]);
    if (actor = nil) or (actor = FPlayer) or not IsRadarVisibleType(actor.ShipType) then
      Continue;

    relativePos := Vector3Subtract(actor.Position, FPlayer.Position);
    if Vector3Length(relativePos) <= FMaxRange then
      Inc(objCount);
  end;

  SetLength(FVisibleObjects, objCount);
  objCount := 0;

  // Второй проход: заполнение массива
  for i := 0 to FEngine.Count - 1 do
  begin
    actor := TSpaceActor(FEngine.Items[i]);
    if (actor = nil) or (actor = FPlayer) or not IsRadarVisibleType(actor.ShipType) then
      Continue;

    relativePos := Vector3Subtract(actor.Position, FPlayer.Position);
    distance := Vector3Length(relativePos);

    if distance <= FMaxRange then
    begin
      FVisibleObjects[objCount].Actor := actor;
      FVisibleObjects[objCount].Distance := distance;
      FVisibleObjects[objCount].HeightDiff := relativePos.y;
      FVisibleObjects[objCount].Projected := ProjectPoint(relativePos, right, forward);
      Inc(objCount);
    end;
  end;
end;

function TRadar.GetObjectColor(Objects: TActorType; var IsHostile: Boolean): TColorB;
begin
  IsHostile := False;
  case Objects of
    Unknow:   Result := GRAY;
    Asteroid: Result := ColorCreate(139, 69, 19, 255);
    Police:   Result := BLUE;
    Station:  Result := GREEN;
    Neutral:  Result := SKYBLUE;
    Traider:  Result := GOLD;
    Pirate:   begin Result := RED; IsHostile := True; end;
    Missle:   begin Result := ORANGE; IsHostile := True; end;
    Beacon:   Result := YELLOW;
    Container:Result := ColorCreate(160, 82, 45, 255);
    Enemy:    begin Result := MAGENTA; IsHostile := True; end;
    Wanted:   begin Result := ColorCreate(255, 69, 0, 255); IsHostile := True; end;
  else Result := YELLOW;
  end;
end;

{ Отрисовка эллиптического фона }
procedure TRadar.DrawRadarBackground;
var
  centerX, centerY, radiusX, radiusY: Integer;
  i: Integer;
  gridColor: TColorB;
begin
  centerX := GetScreenWidth - FRadarSize div 2 - FRadarMargin;
  centerY := GetScreenHeight - (FRadarSize div 4) - FRadarMargin;
  radiusX := FRadarSize div 2;
  radiusY := FRadarSize div 4;

  gridColor := FRadarColor;

  DrawEllipse(centerX, centerY, radiusX, radiusY, ColorCreate(0, 0, 0, 100));
  DrawEllipseLines(centerX, centerY, radiusX, radiusY, gridColor);

  for i := 1 to 3 do
    DrawEllipseLines(centerX, centerY, (radiusX * i) div 3, (radiusY * i) div 3,
                     ColorCreate(gridColor.r, gridColor.g, gridColor.b, 90));

  DrawLine(centerX - radiusX, centerY, centerX + radiusX, centerY,
           ColorCreate(gridColor.r, gridColor.g, gridColor.b, 140));
  DrawLine(centerX, centerY - radiusY, centerX, centerY + radiusY,
           ColorCreate(gridColor.r, gridColor.g, gridColor.b, 140));

  DrawText('F', centerX - 3, centerY - radiusY + 5, 8, gridColor);
  DrawText('B', centerX - 3, centerY + radiusY - 12, 8, gridColor);
  DrawText('R', centerX + radiusX - 10, centerY - 4, 8, gridColor);
  DrawText('L', centerX - radiusX + 4, centerY - 4, 8, gridColor);

  DrawText(PChar(TextFormat('%dkm', Round(FMaxRange))),
           centerX - 12, centerY + radiusY + 5, 8, gridColor);

  // Индикатор игрока в центре
  DrawRectangle(centerX - 3, centerY - 3, 6, 6, gridColor);
end;

{ ИНДИКАТОР ПЛАНЕТЫ (Oolite-style) с определением спереди/сзади }
procedure TRadar.DrawPlanetCompass(cx, cy, radius: Integer; right, forward: TVector3; radarColor: TColorB);
var
  rel: TVector3;
  px, py, dist, scale, sx, sy, dx, dy, val: Single;
  isFront: Boolean;
begin
  if FPlanet = nil then Exit;

  // Проекция положения планеты
  rel := Vector3Subtract(FPlanet.Position, FPlayer.Position);
  dist := Vector3Length(rel);
  px := Vector3DotProduct(rel, right);
  py := Vector3DotProduct(rel, forward);

  // Определяем: планета спереди (dot > 0) или сзади
  isFront := py > 0;

  scale := radius / FMaxRange;
  sx := cx + px * scale;
  sy := cy - py * scale;

  // Ограничение по кругу
  dx := sx - cx; dy := sy - cy;
  val := dx*dx + dy*dy;
  if val > radius*radius then
  begin
    scale := radius / Sqrt(val);
    sx := cx + dx * scale;
    sy := cy + dy * scale;
  end;

  // Фон и рамка
  DrawCircle(cx, cy, radius, ColorCreate(0, 0, 0, 180));
  DrawCircleLines(cx, cy, radius, radarColor);

  // Перекрестие
  DrawLine(cx - radius, cy, cx + radius, cy, ColorCreate(radarColor.r, radarColor.g, radarColor.b, 150));
  DrawLine(cx, cy - radius, cx, cy + radius, ColorCreate(radarColor.r, radarColor.g, radarColor.b, 150));

  // Подпись
  DrawText('PLN', cx - 9, cy - radius - 12, 7, radarColor);

  // Маркер планеты
  if isFront then
  begin
    // Спереди: полностью залитый круг
    DrawCircle(Round(sx), Round(sy), 4, radarColor);
    DrawCircle(Round(sx), Round(sy), 2, BLACK);
  end
  else
  begin
    // Сзади: только контур (как было)
    DrawCircle(Round(sx), Round(sy), 3, radarColor);
    DrawCircle(Round(sx), Round(sy), 1, BLACK);
  end;

  // Дистанция
  DrawText(PChar(TextFormat('%.0f', dist)), cx - 8, cy + radius + 4, 7, radarColor);
end;

{ Отрисовка меток: квадраты + линии высоты + эллиптический clamp }
procedure TRadar.DrawRadarPoints;
var
  i: Integer;
  centerX, centerY, radiusX, radiusY: Integer;
  screenX, screenY, dx, dy: Single;
  color: TColorB;
  IsHostile: Boolean;
  size, lineLen: Integer;
  val, scale: Single;
begin
  centerX := GetScreenWidth - FRadarSize div 2 - FRadarMargin;
  centerY := GetScreenHeight - (FRadarSize div 4) - FRadarMargin;
  radiusX := FRadarSize div 2;
  radiusY := FRadarSize div 4;

  for i := 0 to Length(FVisibleObjects) - 1 do
    with FVisibleObjects[i] do
    begin
      if Distance > FMaxRange then Continue;

      color := GetObjectColor(Actor.ShipType, IsHostile);
      // Больше не применяем модификацию по AlertLevel - используем цвет как есть

      screenX := centerX + (Projected.x / FMaxRange) * radiusX;
      screenY := centerY - (Projected.y / FMaxRange) * radiusY;

      // Эллиптическое ограничение
      dx := screenX - centerX;
      dy := screenY - centerY;
      val := (dx/radiusX)*(dx/radiusX) + (dy/radiusY)*(dy/radiusY);
      if val > 1.0 then
      begin
        scale := 1.0 / Sqrt(val);
        dx := dx * scale;
        dy := dy * scale;
        screenX := centerX + dx;
        screenY := centerY + dy;
      end;

      size := Max(3, Round(6 * (1 - Distance / FMaxRange)));
      DrawRectangle(Round(screenX) - size div 2, Round(screenY) - size div 2,
                    size, size, color);

      if Abs(HeightDiff) > 10.0 then
      begin
        lineLen := Round(Clamp(Abs(HeightDiff) / 25.0, 5, 18));
        if HeightDiff > 0 then
          DrawLineEx(Vector2Create(screenX, screenY),
                     Vector2Create(screenX, screenY + lineLen), 1.5, color)
        else
          DrawLineEx(Vector2Create(screenX, screenY),
                     Vector2Create(screenX, screenY - lineLen), 1.5, color);
      end;
    end;
end;

procedure TRadar.Draw(Camera: TSpaceCamera);
var
  centerX, centerY, radiusX, radiusY: Integer;
  forward, right: TVector3;
begin
  if (FPlayer = nil) or (FEngine = nil) then Exit;

  Update(Camera);
  DrawRadarBackground;

  centerX := GetScreenWidth - FRadarSize div 2 - FRadarMargin;
  centerY := GetScreenHeight - (FRadarSize div 4) - FRadarMargin;
   radiusY := FRadarSize div 4;
  radiusX := FRadarSize div 2;


  // Векторы для компаса (те же, что и для радара)
  forward := Vector3Subtract(Camera.Camera.target, Camera.Camera.position);
  forward := Vector3Normalize(forward);
  right   := Vector3CrossProduct(forward, Camera.Camera.up);
  right   := Vector3Normalize(right);

  // Рисуем индикатор планеты слева внизу от эллипса
  DrawPlanetCompass(centerX - radiusX - 30, centerY, 18, right, forward, FRadarColor);

  // Метки объектов (поверх компаса и фона)
  DrawRadarPoints;
end;

end.
