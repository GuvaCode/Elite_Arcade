unit ScreenStation;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, ScreenManager, raylib, global, uStationTrade;

const
  SCREEN_STATION = $0003;

type
  TScreenStation = class(TGameScreen)
  private
    FStationName: string;
    FTradeScreen: TStationTradeScreen;
  public
    procedure Init; override;
    procedure Shutdown; override;
    procedure Update(MoveCount: Single); override;
    procedure Render; override;
    procedure Show; override;
    procedure Hide; override;
  end;

implementation

procedure TScreenStation.Init;
begin
  FStationName := 'Station';
  FTradeScreen := nil;
end;

procedure TScreenStation.Shutdown;
begin
  if Assigned(FTradeScreen) then
    FreeAndNil(FTradeScreen);
end;

procedure TScreenStation.Update(MoveCount: Single);
begin
  if IsKeyReleased(KEY_E) or FTradeScreen.NeedUndock then
    ExitScreen(SCREEN_SPACE);

  if Assigned(FTradeScreen) then
  begin
    FTradeScreen.Update(MoveCount);
    if FTradeScreen.NeedUndock then
      ExitScreen(SCREEN_SPACE);
  end;
end;

procedure TScreenStation.Render;
var
  TextSize: TVector2;
  CenterX, CenterY: Integer;
begin
  inherited Render;

  if Assigned(FTradeScreen) then
  begin
    FTradeScreen.Render;
  end
  else
  begin
    CenterX := GetScreenWidth div 2;
    CenterY := GetScreenHeight div 2;

    TextSize := MeasureTextEx(GameFont, PChar(FStationName), FONT_SIZE * 3, 1);
    DrawTextEx(GameFont, PChar(FStationName),
      Vector2Create(CenterX - TextSize.x / 2, CenterY - TextSize.y / 2),
      FONT_SIZE * 3, 1, BLACK);
  end;

  DrawFPS(10, 10);
end;

procedure TScreenStation.Show;
begin
  inherited Show;
  NewGame := False;
  if FTradeScreen = nil then
  begin
    FStationName := Universe.GetStationTypeName(Universe.GetCurrentPlanetIndex);
    FTradeScreen := TStationTradeScreen.Create(
      Universe.GetPlanetName(Universe.GetCurrentPlanetIndex),
      Universe.GetCurrentPlanetIndex);
      NewGame := False;
  end;
  ShowCursor;
end;

procedure TScreenStation.Hide;
begin
  inherited Hide;
  if Assigned(FTradeScreen) then
    FreeAndNil(FTradeScreen);
end;

end.
