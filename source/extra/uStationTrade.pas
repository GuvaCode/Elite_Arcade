unit uStationTrade;
{$mode ObjFPC}{$H+}
interface
uses
  Classes, SysUtils, raylib, raymath, raygui, global, EliteUniverse, r3d,
  rlgui.layout, rlgui.components, uequipment, Math, GameSounds;

const
  TRADE_TAB_MARKET = 0;
  TRADE_TAB_FUEL = 1;
  TRADE_TAB_STATUS = 2;
  TRADE_TAB_SHIPYARD = 3;
  TRADE_TAB_EQUIPMENT = 4;
  TRADE_TAB_CONTRACTS = 5;
  TRADE_TAB_GALAXYMAP = 6;

  PANEL_W = 800;
  PANEL_H = 600;
  STATION_SOUND_COUNT = 5;

  StationSoundFiles: array[0..STATION_SOUND_COUNT - 1] of string = (
    'data/sound/station/bgs-ambi_station1.ogg',
    'data/sound/station/bgs-ambi_station2.ogg',
    'data/sound/station/bgs-ambi_station3.ogg',
    'data/sound/station/bgs-ambi_station4.ogg',
    'data/sound/station/bgs-ambi_station5.ogg'
  );

type
  // Тип для возврата динамического массива из функции (требование Free Pascal)
  TIntegerArray = array of Integer;

  { TStationTradeScreen }
  TStationTradeScreen = class
  private
    FManager: TGuiManager;
    FWindowBox: TWindowBox;
    FTabBar: TTabBar;

    // Market
    FMarketPanel: TPanel;
    FMarketList: TListView;
    FBuyPanel: TPanel;
    FBuyGoodLabel: TLabel;
    FBuyPriceLabel: TLabel;
    FBuyAvailLabel: TLabel;
    FBuyCargoLabel: TLabel;
    FBuySpinner: TSpinner;
    FBuyButton: TButton;
    FCargoPanel: TPanel;
    FCargoList: TListView;
    FSellPanel: TPanel;
    FSellInfoLabel: TLabel;
    FSellCargoLabel: TLabel;
    FSellSpinner: TSpinner;
    FSellButton: TButton;

    // Fuel
    FFuelPanel: TPanel;
    FFuelInfoLabel: TLabel;
    FFuelSlider: TSlider;
    FFuelBuyButton: TButton;
    FFuelCostLabel: TLabel;
    FFuelCashLabel: TLabel;

    // Shipyard
    FShipyardPanel: TPanel;
    FShipList: TListView;
    FShipInfoLabel: TLabel;
    FShipPriceLabel: TLabel;
    FShipBuyButton: TButton;
    FShipCurrentLabel: TLabel;
    FSelectedShip: Integer;

    // Equipment
    FEquipmentPanel: TPanel;
    FEquipmentList: TListView;
    FEquipmentInfoLabel: TLabel;
    FEquipmentPriceLabel: TLabel;
    FEquipmentBuyButton: TButton;
    FSelectedEquipment: Integer;

    // Contracts
    FContractsPanel: TPanel;
    FContractsList: TListView;
    FContractsInfoLabel: TLabel;
    FContractsAcceptButton: TButton;
    FSelectedContract: Integer;

    // Planet & Pilot
    FPlanetPanel: TPanel;
    FPilotPanel: TPanel;

    // Galaxy Map
    FGalaxyMapPanel: TPanel;
    FGalaxySearchPanel: TPanel;
    FGalaxySearchBox: TTextBox;
    FGalaxySearchList: TListView;
    FGalaxyInfoPanel: TPanel;
    FGalaxySelectedPlanet: Integer;
    FGalaxyHoverPlanet: Integer;
    FGalaxyZoom: Single;
    FGalaxyOffsetX: Single;
    FGalaxyOffsetY: Single;
    FGalaxyDragging: Boolean;
    FGalaxyDragStart: TVector2;
    FGalaxyDragOffsetStart: TVector2;
    FGalaxyRender: Boolean;

    // Маршрут
    FGalaxyRoute: TIntegerArray;
    FGalaxyLastSelectedPlanet: Integer;

    FUndockLabel: TLabel;
    FCashLabel: TLabel;
    FActiveTab: Integer;
    FSelectedGood: Integer;
    FBuyAmount: Integer;
    FSellAmount: Integer;
    FSellGood: Integer;
    FStationName: string;
    FStationSound: TMusic;
    FSoundIndex: Integer;
    FNeedUndock: Boolean;
    FConfirmDialog: TMessageBox;
    FHangarModel: Tr3d_Model;
    FHangarCamera: TCamera3D;
    FLight: Integer;
    FHangarAngle: Single;

    procedure BuildMarketList;
    procedure BuildCargoList;
    function FormatPrice(Price: Integer): string;
    function FormatCash(Cash: Integer): string;
    procedure DrawBackground;
    procedure DrawGalaxyMap;
    function GalaxyEconomyColor(Economy: Integer): TColorB;
    procedure GalaxyUpdateSearch;
    function GalaxyFindNearest(SX, SY: Single): Integer;
    function CalculateGalaxyRoute(StartIdx, EndIdx: Integer): TIntegerArray;

    procedure OnTabChange(Sender: TObject; Active: Integer);
    procedure OnMarketSelect(Sender: TObject; Active: Integer);
    procedure OnCargoSelect(Sender: TObject; Active: Integer);
    procedure OnBuyClick(Sender: TObject);
    procedure OnSellClick(Sender: TObject);
    procedure OnFuelBuyClick(Sender: TObject);
    procedure OnWindowClose(Sender: TObject);
    procedure OnUndockConfirm(Sender: TObject; Button: Integer);
    procedure OnBuySpinnerChange(Sender: TObject; Value: Integer);
    procedure OnSellSpinnerChange(Sender: TObject; Value: Integer);
    procedure OnShipSelect(Sender: TObject; Active: Integer);
    procedure OnShipBuyClick(Sender: TObject);
    procedure OnEquipmentSelect(Sender: TObject; Active: Integer);
    procedure OnEquipmentBuyClick(Sender: TObject);
    procedure OnContractSelect(Sender: TObject; Active: Integer);
    procedure OnContractAcceptClick(Sender: TObject);
    procedure OnGalaxySearchChange(Sender: TObject);
    procedure OnGalaxySearchSelect(Sender: TObject; Active: Integer);

    procedure LayoutTabs;
    procedure LayoutMarketTab;
    procedure LayoutFuelTab;
    procedure LayoutStatusTab;
    procedure LayoutShipyardTab;
    procedure LayoutEquipmentTab;
    procedure LayoutContractsTab;
    procedure LayoutGalaxyMapTab;
    procedure HideAllTabs;

  public
    constructor Create(const AStationName: string; StationIndex: Integer);
    destructor Destroy; override;
    procedure Update(DeltaTime: Single);
    procedure Render;
    property NeedUndock: Boolean read FNeedUndock;
  end;

implementation

constructor TStationTradeScreen.Create(const AStationName: string; StationIndex: Integer);
begin
  inherited Create;

  FActiveTab := TRADE_TAB_MARKET;
  FSelectedGood := -1;
  FBuyAmount := 1;
  FSellAmount := 0;
  FSellGood := -1;
  FNeedUndock := False;
  FStationName := AStationName;

  FGalaxySelectedPlanet := -1;
  FGalaxyHoverPlanet := -1;
  FGalaxyZoom := 1.0;
  FGalaxyOffsetX := 0;
  FGalaxyOffsetY := 0;
  FGalaxyDragging := False;
  FGalaxyRender := True;

  // Инициализация маршрута
  FGalaxyLastSelectedPlanet := -2;
  SetLength(FGalaxyRoute, 0);

  case Universe.GetStationType(0) of
    stCoriolis:     FHangarModel := R3D_LoadModelEx(PAnsiChar('data/models/stations/corr_cor.glb'), R3D_IMPORT_MESH_DATA);
    stDodecahedron: FHangarModel := R3D_LoadModelEx(PAnsiChar('data/models/stations/corr_dodo.glb'), R3D_IMPORT_MESH_DATA);
    stIcosahedron:  FHangarModel := R3D_LoadModelEx(PAnsiChar('data/models/stations/corr_ico.glb'), R3D_IMPORT_MESH_DATA);
  else
    FHangarModel := R3D_LoadModelEx(PAnsiChar('data/models/stations/cor_her.glb'), R3D_IMPORT_MESH_DATA);
  end;

  FHangarCamera.position := Vector3Create(9.33, 59.27, 14.73);
  FHangarCamera.target := Vector3Create(10.32, 59.12, 14.75);
  FHangarCamera.up := Vector3Create(0, 1, 0);
  FHangarCamera.fovy := 60;
  FHangarCamera.projection := CAMERA_PERSPECTIVE;

  FLight := R3D_CreateLight(R3D_LIGHT_DIR);
  R3D_SetLightDirection(FLight, Vector3Normalize(Vector3Create(-0.3, -1.0, 0.5)));
  R3D_SetLightRange(FLight, 30.0);
  R3D_SetLightEnergy(FLight, 2.0);
  R3D_SetLightColor(FLight, ColorCreate(255, 240, 220, 255));
  R3D_EnableLight(FLight);

  FHangarAngle := 0;

  FSoundIndex := Random(STATION_SOUND_COUNT);
  FStationSound := LoadMusicStream(PChar(StationSoundFiles[FSoundIndex]));
  SetMusicVolume(FStationSound, FXSoundVolume);
  PlayMusicStream(FStationSound);

  FManager := TGuiManager.Create;
  FWindowBox := TWindowBox.Create(FManager);
  FWindowBox.RelativeLeft := (GetScreenWidth - PANEL_W) div 2;
  FWindowBox.RelativeTop := (GetScreenHeight - PANEL_H) div 2;
  FWindowBox.Width := PANEL_W;
  FWindowBox.Height := PANEL_H;
  FWindowBox.Caption := FStationName + ' - Trading Post';
  FWindowBox.OnClose := @OnWindowClose;

  FTabBar := TTabBar.Create(FWindowBox);
  FTabBar.RelativeLeft := 10;
  FTabBar.RelativeTop := 28;
  FTabBar.Width := PANEL_W - 20;
  FTabBar.Height := 24;
  FTabBar.Caption := 'Market;Fuel;Status;Shipyard;Equipment;Contracts;GalaxyMap';
  FTabBar.OnChange := @OnTabChange;
  FTabBar.TabWidth := 108;

  FUndockLabel := TLabel.Create(FWindowBox);
  FUndockLabel.RelativeLeft := 0;
  FUndockLabel.RelativeTop := PANEL_H - 26;
  FUndockLabel.Width := PANEL_W;
  FUndockLabel.Height := 20;
  FUndockLabel.Caption := '';//'Press [E] to undock';
  FUndockLabel.TextAlignment := TEXT_ALIGN_CENTER;

  FCashLabel := TLabel.Create(FWindowBox);
  FCashLabel.RelativeLeft := 10;
  FCashLabel.RelativeTop := PANEL_H - 26;
  FCashLabel.Width := PANEL_W;
  FCashLabel.Height := 20;
  FCashLabel.TextAlignment := TEXT_ALIGN_LEFT;
  FCashLabel.Caption := 'Cash: ' + FormatCash(Universe.GetCash) + ' CR';

  // Market
  FMarketPanel := TPanel.Create(FWindowBox);
  FMarketPanel.Visible := False;
  FMarketPanel.Caption := 'MARKET';
  FMarketList := TListView.Create(FMarketPanel);
  FMarketList.OnChange := @OnMarketSelect;

  FBuyPanel := TPanel.Create(FWindowBox);
  FBuyPanel.Visible := False;
  FBuyPanel.Caption := 'BUY';
  FBuyGoodLabel := TLabel.Create(FBuyPanel);
  FBuyPriceLabel := TLabel.Create(FBuyPanel);
  FBuyAvailLabel := TLabel.Create(FBuyPanel);
  FBuyCargoLabel := TLabel.Create(FBuyPanel);
  FBuySpinner := TSpinner.Create(FBuyPanel);
  FBuySpinner.OnChange := @OnBuySpinnerChange;
  FBuyButton := TButton.Create(FBuyPanel);
  FBuyButton.Caption := 'Buy';
  FBuyButton.OnButtonClick := @OnBuyClick;

  FCargoPanel := TPanel.Create(FWindowBox);
  FCargoPanel.Visible := False;
  FCargoPanel.Caption := 'YOUR CARGO';
  FCargoList := TListView.Create(FCargoPanel);
  FCargoList.OnChange := @OnCargoSelect;

  FSellPanel := TPanel.Create(FWindowBox);
  FSellPanel.Visible := False;
  FSellPanel.Caption := 'SELL';
  FSellInfoLabel := TLabel.Create(FSellPanel);
  FSellCargoLabel := TLabel.Create(FSellPanel);
  FSellSpinner := TSpinner.Create(FSellPanel);
  FSellSpinner.OnChange := @OnSellSpinnerChange;
  FSellButton := TButton.Create(FSellPanel);
  FSellButton.Caption := 'Sell';
  FSellButton.OnButtonClick := @OnSellClick;

  // Fuel
  FFuelPanel := TPanel.Create(FWindowBox);
  FFuelPanel.Visible := False;
  FFuelPanel.Caption := 'FUEL STATION';
  FFuelInfoLabel := TLabel.Create(FFuelPanel);
  FFuelSlider := TSlider.Create(FFuelPanel);
  FFuelBuyButton := TButton.Create(FFuelPanel);
  FFuelBuyButton.Caption := 'Buy Fuel';
  FFuelBuyButton.OnButtonClick := @OnFuelBuyClick;
  FFuelCostLabel := TLabel.Create(FFuelPanel);
  FFuelCashLabel := TLabel.Create(FFuelPanel);

  // Shipyard
  FShipyardPanel := TPanel.Create(FWindowBox);
  FShipyardPanel.Visible := False;
  FShipyardPanel.Caption := 'SHIPYARD';
  FShipList := TListView.Create(FShipyardPanel);
  FShipList.OnChange := @OnShipSelect;
  FShipInfoLabel := TLabel.Create(FShipyardPanel);
  FShipPriceLabel := TLabel.Create(FShipyardPanel);
  FShipBuyButton := TButton.Create(FShipyardPanel);
  FShipBuyButton.Caption := 'Buy Ship';
  FShipBuyButton.OnButtonClick := @OnShipBuyClick;
  FShipCurrentLabel := TLabel.Create(FShipyardPanel);
  FSelectedShip := -1;

  // Equipment
  FEquipmentPanel := TPanel.Create(FWindowBox);
  FEquipmentPanel.Visible := False;
  FEquipmentPanel.Caption := 'EQUIPMENT';
  FEquipmentList := TListView.Create(FEquipmentPanel);
  FEquipmentList.OnChange := @OnEquipmentSelect;
  FEquipmentInfoLabel := TLabel.Create(FEquipmentPanel);
  FEquipmentPriceLabel := TLabel.Create(FEquipmentPanel);
  FEquipmentBuyButton := TButton.Create(FEquipmentPanel);
  FEquipmentBuyButton.Caption := 'Buy';
  FEquipmentBuyButton.OnButtonClick := @OnEquipmentBuyClick;
  FSelectedEquipment := -1;

  // Contracts
  FContractsPanel := TPanel.Create(FWindowBox);
  FContractsPanel.Visible := False;
  FContractsPanel.Caption := 'PASSENGER CONTRACTS';
  FContractsList := TListView.Create(FContractsPanel);
  FContractsList.OnChange := @OnContractSelect;
  FContractsInfoLabel := TLabel.Create(FContractsPanel);
  FContractsAcceptButton := TButton.Create(FContractsPanel);
  FContractsAcceptButton.Caption := 'Accept';
  FContractsAcceptButton.OnButtonClick := @OnContractAcceptClick;
  FSelectedContract := -1;

  // Galaxy Map
  FGalaxyMapPanel := TPanel.Create(FWindowBox);
  FGalaxyMapPanel.Visible := False;
  FGalaxyMapPanel.Caption := 'GALAXY MAP';

  FGalaxySearchPanel := TPanel.Create(FWindowBox);
  FGalaxySearchPanel.Visible := False;
  FGalaxySearchPanel.Caption := 'FIND PLANET';

  FGalaxySearchBox := TTextBox.Create(FGalaxySearchPanel);
  FGalaxySearchBox.OnChange := @OnGalaxySearchChange;

  FGalaxySearchList := TListView.Create(FGalaxySearchPanel);
  FGalaxySearchList.OnChange := @OnGalaxySearchSelect;

  FGalaxyInfoPanel := TPanel.Create(FWindowBox);
  FGalaxyInfoPanel.Visible := False;
  FGalaxyInfoPanel.Caption := 'SYSTEM INFO';

  FPlanetPanel := TPanel.Create(FWindowBox);
  FPlanetPanel.Visible := False;
  FPlanetPanel.Caption := 'PLANET';

  FPilotPanel := TPanel.Create(FWindowBox);
  FPilotPanel.Visible := False;
  FPilotPanel.Caption := 'PILOT STATUS';

  FConfirmDialog := TMessageBox.Create(FManager);
  FConfirmDialog.OnResult := @OnUndockConfirm;

  BuildMarketList;
  BuildCargoList;
  LayoutTabs;
end;

destructor TStationTradeScreen.Destroy;
begin
  StopMusicStream(FStationSound);
  UnloadMusicStream(FStationSound);
  R3D_DestroyLight(FLight);
  R3D_UnloadModel(FHangarModel, True);
  FManager.Free;
  inherited Destroy;
end;

function TStationTradeScreen.FormatPrice(Price: Integer): string;
begin
  Result := FormatFloat('0.0', Price / 10.0);
end;

function TStationTradeScreen.FormatCash(Cash: Integer): string;
begin
  Result := FormatFloat('0.0', Cash / 10.0);
end;

procedure TStationTradeScreen.BuildMarketList;
var
  i: Integer;
  S, Line: string;
begin
  S := '';
  for i := 0 to Universe.GetTradeGoodCount - 1 do
  begin
    Line := Format('%-14s %5s  %3d  %6s CR',
      [Universe.GetTradeGoodName(i),
       Universe.GetTradeGoodUnit(i),
       Universe.GetQuantity(i),
       FormatPrice(Universe.GetPrice(i))]);
    if S <> '' then S := S + ';' + Line
    else S := Line;
  end;
  FMarketList.Caption := S;
end;

procedure TStationTradeScreen.BuildCargoList;
var
  i, Amount: Integer;
  S, Line: string;
begin
  S := '';
  for i := 0 to Universe.GetTradeGoodCount - 1 do
  begin
    Amount := Universe.GetCargoAmount(i);
    if Amount > 0 then
    begin
      Line := Format('%-14s %5s  %3d',
        [Universe.GetTradeGoodName(i), Universe.GetTradeGoodUnit(i), Amount]);
      if S <> '' then S := S + ';' + Line
      else S := Line;
    end;
  end;
  if S = '' then S := '(empty)';
  FCargoList.Caption := S;
end;

procedure TStationTradeScreen.HideAllTabs;
begin
  FMarketPanel.Visible := False;
  FBuyPanel.Visible := False;
  FCargoPanel.Visible := False;
  FSellPanel.Visible := False;
  FFuelPanel.Visible := False;
  FShipyardPanel.Visible := False;
  FEquipmentPanel.Visible := False;
  FContractsPanel.Visible := False;
  FPlanetPanel.Visible := False;
  FPilotPanel.Visible := False;
  FGalaxyMapPanel.Visible := False;
  FGalaxySearchPanel.Visible := False;
  FGalaxyInfoPanel.Visible := False;
end;

procedure TStationTradeScreen.LayoutTabs;
begin
  HideAllTabs;
  case FActiveTab of
    TRADE_TAB_MARKET:     LayoutMarketTab;
    TRADE_TAB_FUEL:       LayoutFuelTab;
    TRADE_TAB_STATUS:     LayoutStatusTab;
    TRADE_TAB_SHIPYARD:   LayoutShipyardTab;
    TRADE_TAB_EQUIPMENT:  LayoutEquipmentTab;
    TRADE_TAB_CONTRACTS:  LayoutContractsTab;
    TRADE_TAB_GALAXYMAP:  LayoutGalaxyMapTab;
  end;
end;

// ==================== GALAXY MAP ====================

procedure TStationTradeScreen.LayoutGalaxyMapTab;
var
  MapW, RightW, RightX, RightH: Integer;
begin
  // Вычисляем размеры для идеального выравнивания
  MapW := 490;
  RightW := 280; // 800 - 20 (отступы) - 490 = 290. Берём 280 для запаса.
  RightX := 10 + MapW + 10; // 510
  RightH := PANEL_H - 58 - 30; // 512

  FGalaxyMapPanel.Visible := True;
  FGalaxyMapPanel.RelativeLeft := 10;
  FGalaxyMapPanel.RelativeTop := 58;
  FGalaxyMapPanel.Width := MapW;
  FGalaxyMapPanel.Height := RightH;

  // Панель поиска: уменьшена по высоте (200px), выровнена по ширине правой колонки
  FGalaxySearchPanel.Visible := True;
  FGalaxySearchPanel.RelativeLeft := RightX;
  FGalaxySearchPanel.RelativeTop := 58;
  FGalaxySearchPanel.Width := RightW;
  FGalaxySearchPanel.Height := 200;

  // Элементы ВНУТРИ панели поиска (координаты относительны её клиентской области)
  FGalaxySearchBox.RelativeLeft := 0;
  FGalaxySearchBox.RelativeTop := 0;
  FGalaxySearchBox.Width := RightW - 8; // Учитываем ClientMargins панели (4+4)
  FGalaxySearchBox.Height := 24;

  FGalaxySearchList.RelativeLeft := 0;
  FGalaxySearchList.RelativeTop := 28; // Сразу под TextBox (24 + 4 отступ)
  FGalaxySearchList.Width := RightW - 8;
  FGalaxySearchList.Height := 200 - 32 - 28; // 140px (Высота панели - заголовок - отступы)

  // Панель информации: строго под панелью поиска, занимает всё оставшееся место
  FGalaxyInfoPanel.Visible := True;
  FGalaxyInfoPanel.RelativeLeft := RightX;
  FGalaxyInfoPanel.RelativeTop := 58 + 200 + 10; // 220
  FGalaxyInfoPanel.Width := RightW;
  FGalaxyInfoPanel.Height := RightH - 210; // 302

  FCashLabel.Caption := 'Cash: ' + FormatCash(Universe.GetCash) + ' CR';
end;

procedure TStationTradeScreen.GalaxyUpdateSearch;
var
  i: Integer;
  ListStr: string;
  Query: string;
  PName: string;
begin
  Query := UpperCase(StrPas(FGalaxySearchBox.Text));
  ListStr := '';

  if Query = '' then
  begin
    FGalaxySearchList.Caption := '';
    Exit;
  end;

  for i := 0 to GALAXY_SIZE - 1 do
  begin
    PName := Universe.GetPlanetName(i);
    if Pos(Query, UpperCase(PName)) > 0 then
    begin
      if ListStr <> '' then
        ListStr := ListStr + ';' + PName
      else
        ListStr := PName;
    end;
  end;

  if ListStr = '' then
    ListStr := '(no matches)';

  FGalaxySearchList.Caption := ListStr;
end;

procedure TStationTradeScreen.OnGalaxySearchChange(Sender: TObject);
begin
  GalaxyUpdateSearch;
end;

procedure TStationTradeScreen.OnGalaxySearchSelect(Sender: TObject; Active: Integer);
var
  i, count: Integer;
  Query: string;
begin
  if Active < 0 then
  begin
    FGalaxySelectedPlanet := -1;
    Exit;
  end;

  Query := UpperCase(StrPas(FGalaxySearchBox.Text));
  if Query = '' then Exit;

  count := 0;
  for i := 0 to GALAXY_SIZE - 1 do
  begin
    if Pos(Query, UpperCase(Universe.GetPlanetName(i))) > 0 then
    begin
      if count = Active then
      begin
        FGalaxySelectedPlanet := i;
        Exit;
      end;
      Inc(count);
    end;
  end;
  FGalaxySelectedPlanet := -1;
end;

function TStationTradeScreen.GalaxyEconomyColor(Economy: Integer): TColorB;
begin
  case Economy of
    0: Result := ColorCreate(255, 255, 255, 255);
    1: Result := ColorCreate(255, 234, 0, 255);
    2: Result := ColorCreate(255, 218, 0, 255);
    3: Result := ColorCreate(255, 202, 0, 255);
    4: Result := ColorCreate(255, 186, 0, 255);
    5: Result := ColorCreate(255, 170, 0, 255);
    6: Result := ColorCreate(255, 154, 0, 255);
    7: Result := ColorCreate(255, 138, 0, 255);
  else
    Result := WHITE;
  end;
end;

function TStationTradeScreen.GalaxyFindNearest(SX, SY: Single): Integer;
var
  i, BestIdx: Integer;
  BestDist, D: Single;
  ScrX, ScrY, ScaleX, ScaleY: Single;
  P: TPlanet;
  CL, CT, CW, CH: Integer;
begin
  BestIdx := -1;
  BestDist := 15.0;

  // Координаты области отрисовки карты (внутри FGalaxyMapPanel)
  CL := FGalaxyMapPanel.Left + 4;
  CT := FGalaxyMapPanel.Top + 28;
  CW := FGalaxyMapPanel.Width - 8;
  CH := FGalaxyMapPanel.Height - 32;

  ScaleX := CW / (256.0 * FGalaxyZoom);
  ScaleY := CH / (256.0 * FGalaxyZoom);

  for i := 0 to GALAXY_SIZE - 1 do
  begin
    P := Universe.GetPlanet(i);
    ScrX := CL + P.X * ScaleX + FGalaxyOffsetX;
    ScrY := CT + P.Y * ScaleY + FGalaxyOffsetY;
    D := Sqrt(Sqr(SX - ScrX) + Sqr(SY - ScrY));
    if D < BestDist then
    begin
      BestDist := D;
      BestIdx := i;
    end;
  end;
  Result := BestIdx;
end;

function TStationTradeScreen.CalculateGalaxyRoute(StartIdx, EndIdx: Integer): TIntegerArray;
var
  Queue: array of Integer;
  Visited: array[0..GALAXY_SIZE - 1] of Boolean;
  Parent: array[0..GALAXY_SIZE - 1] of Integer;
  Head, Tail, Current, i: Integer;
  Dist: Integer;
  Path: TIntegerArray;
begin
  SetLength(Result, 0);
  if (StartIdx < 0) or (EndIdx < 0) or (StartIdx = EndIdx) then Exit;

  SetLength(Queue, GALAXY_SIZE);
  FillChar(Visited, SizeOf(Visited), 0);
  for i := 0 to GALAXY_SIZE - 1 do
    Parent[i] := -1;

  Head := 0;
  Tail := 0;
  Queue[Tail] := StartIdx;
  Inc(Tail);
  Visited[StartIdx] := True;

  // Поиск в ширину (BFS)
  while Head < Tail do
  begin
    Current := Queue[Head];
    Inc(Head);

    if Current = EndIdx then
      Break;

    // Все прыжки ограничены максимальным запасом топлива 7.0 LY (MAX_FUEL = 70)
    for i := 0 to GALAXY_SIZE - 1 do
    begin
      if not Visited[i] then
      begin
        Dist := Universe.DistanceBetween(Current, i);
        if Dist <= MAX_FUEL then
        begin
          Visited[i] := True;
          Parent[i] := Current;
          Queue[Tail] := i;
          Inc(Tail);
        end;
      end;
    end;
  end;

  // Если путь не найден
  if not Visited[EndIdx] then
    Exit;

  // Восстанавливаем путь от конца к началу
  Current := EndIdx;
  SetLength(Path, 0);
  while Current <> -1 do
  begin
    SetLength(Path, Length(Path) + 1);
    Path[High(Path)] := Current;
    Current := Parent[Current];
  end;

  // Переворачиваем массив, чтобы путь шел от Старта к Финишу
  for i := 0 to (Length(Path) div 2) - 1 do
  begin
    Current := Path[i];
    Path[i] := Path[High(Path) - i];
    Path[High(Path) - i] := Current;
  end;

  Result := Path;
end;

procedure TStationTradeScreen.DrawGalaxyMap;
var
  i: Integer;
  P: TPlanet;
  SX, SY, CurSX, CurSY: Single;
  RouteSX, RouteSY, RouteCurSX, RouteCurSY: Single;
  MousePos: TVector2;
  NameStr: string;
  TextSize: TVector2;
  DotColor: TColorB;
  BlobSize: Single;
  Wheel, OldScaleX, OldScaleY, MGX, MGY, ScaleX, ScaleY: Single;
  CL, CT, CW, CH: Integer;
  InfoY: Integer;
  DistLY: Single;
begin
  if not FGalaxyMapPanel.Visible then Exit;
  if not FGalaxyRender then Exit;

  CL := FGalaxyMapPanel.Left + 4;
  CT := FGalaxyMapPanel.Top + 28;
  CW := FGalaxyMapPanel.Width - 8;
  CH := FGalaxyMapPanel.Height - 32;

  ScaleX := CW / (256.0 * FGalaxyZoom);
  ScaleY := CH / (256.0 * FGalaxyZoom);
  MousePos := GetMousePosition;

  // === ПЕРЕСЧЕТ МАРШРУТА ПРИ ИЗМЕНЕНИИ ВЫБОРА ===
  if FGalaxySelectedPlanet <> FGalaxyLastSelectedPlanet then
  begin
    FGalaxyLastSelectedPlanet := FGalaxySelectedPlanet;
    if FGalaxySelectedPlanet >= 0 then
      FGalaxyRoute := CalculateGalaxyRoute(Universe.GetCurrentPlanetIndex, FGalaxySelectedPlanet)
    else
      SetLength(FGalaxyRoute, 0);
  end;

  // Zoom
  if CheckCollisionPointRec(MousePos, RectangleCreate(CL, CT, CW, CH)) then
  begin
    Wheel := GetMouseWheelMove;
    if Wheel <> 0 then
    begin
      OldScaleX := ScaleX;
      OldScaleY := ScaleY;
      FGalaxyZoom := EnsureRange(FGalaxyZoom + Wheel * 0.25, 0.5, 5.0);
      ScaleX := CW / (256.0 * FGalaxyZoom);
      ScaleY := CH / (256.0 * FGalaxyZoom);
      MGX := (MousePos.x - CL - FGalaxyOffsetX) / OldScaleX;
      MGY := (MousePos.y - CT - FGalaxyOffsetY) / OldScaleY;
      FGalaxyOffsetX := MousePos.x - CL - MGX * ScaleX;
      FGalaxyOffsetY := MousePos.y - CT - MGY * ScaleY;
    end;
  end;

  // Drag (right button)
  if IsMouseButtonPressed(MOUSE_RIGHT_BUTTON) and
     CheckCollisionPointRec(MousePos, RectangleCreate(CL, CT, CW, CH)) then
  begin
    FGalaxyDragging := True;
    FGalaxyDragStart := MousePos;
    FGalaxyDragOffsetStart.x := FGalaxyOffsetX;
    FGalaxyDragOffsetStart.y := FGalaxyOffsetY;
  end;
  if FGalaxyDragging and IsMouseButtonDown(MOUSE_RIGHT_BUTTON) then
  begin
    FGalaxyOffsetX := FGalaxyDragOffsetStart.x + (MousePos.x - FGalaxyDragStart.x);
    FGalaxyOffsetY := FGalaxyDragOffsetStart.y + (MousePos.y - FGalaxyDragStart.y);
  end;
  if IsMouseButtonReleased(MOUSE_RIGHT_BUTTON) then
    FGalaxyDragging := False;

  BeginScissorMode(CL, CT, CW, CH);

  // === ОТРИСОВКА МАРШРУТА СЕРЫМИ ЛИНИЯМИ (до отрисовки планет, чтобы линии были под ними) ===
  if Length(FGalaxyRoute) > 1 then
  begin
    for i := 0 to High(FGalaxyRoute) - 1 do
    begin
      P := Universe.GetPlanet(FGalaxyRoute[i]);
      RouteSX := CL + P.X * ScaleX + FGalaxyOffsetX;
      RouteSY := CT + P.Y * ScaleY + FGalaxyOffsetY;

      P := Universe.GetPlanet(FGalaxyRoute[i+1]);
      RouteCurSX := CL + P.X * ScaleX + FGalaxyOffsetX;
      RouteCurSY := CT + P.Y * ScaleY + FGalaxyOffsetY;

      DrawLine(Trunc(RouteSX), Trunc(RouteSY), Trunc(RouteCurSX), Trunc(RouteCurSY), ColorCreate(150, 150, 150, 200));
    end;
  end;

  for i := 0 to GALAXY_SIZE - 1 do
  begin
    P := Universe.GetPlanet(i);
    SX := CL + P.X * ScaleX + FGalaxyOffsetX;
    SY := CT + P.Y * ScaleY + FGalaxyOffsetY;

    if (SX < CL - 20) or (SX > CL + CW + 20) or
       (SY < CT - 20) or (SY > CT + CH + 20) then Continue;

    DotColor := GalaxyEconomyColor(P.Economy);
    BlobSize := 2.0;
    if (i = FGalaxySelectedPlanet) or (i = FGalaxyHoverPlanet) then BlobSize := 4.0;

    if i = Universe.GetCurrentPlanetIndex then
    begin
      DrawCircle(Trunc(SX), Trunc(SY), 7, ColorCreate(0, 255, 0, 100));
      DrawCircle(Trunc(SX), Trunc(SY), 5, DotColor);
    end
    else
      DrawCircle(Trunc(SX), Trunc(SY), BlobSize, DotColor);

    if (i = FGalaxySelectedPlanet) or (i = FGalaxyHoverPlanet) or (i = Universe.GetCurrentPlanetIndex) then
    begin
      NameStr := Universe.GetPlanetName(i);
      TextSize := MeasureTextEx(GameFont, PChar(NameStr), FONT_SIZE, 1);
      DrawTextEx(GameFont, PChar(NameStr),
        Vector2Create(SX + 10, SY - TextSize.y / 2),
        FONT_SIZE, 1, ColorCreate(255, 255, 200, 255));
    end;
  end;

  // Crosshair on current
  P := Universe.GetPlanet(Universe.GetCurrentPlanetIndex);
  CurSX := CL + P.X * ScaleX + FGalaxyOffsetX;
  CurSY := CT + P.Y * ScaleY + FGalaxyOffsetY;
  DrawLine(Trunc(CurSX - 10), Trunc(CurSY), Trunc(CurSX + 10), Trunc(CurSY), GREEN);
  DrawLine(Trunc(CurSX), Trunc(CurSY - 10), Trunc(CurSX), Trunc(CurSY + 10), GREEN);

  // Select (left click)
  if not FGalaxyDragging then
  begin
    if CheckCollisionPointRec(MousePos, RectangleCreate(CL, CT, CW, CH)) then
    begin
      FGalaxyHoverPlanet := GalaxyFindNearest(MousePos.x, MousePos.y);
      if IsMouseButtonPressed(MOUSE_LEFT_BUTTON) then
        FGalaxySelectedPlanet := FGalaxyHoverPlanet;
    end
    else
      FGalaxyHoverPlanet := -1;
  end
  else
    FGalaxyHoverPlanet := -1;

  EndScissorMode;

  // Info panel content (отрисовка вручную поверх панели)
  if FGalaxySelectedPlanet >= 0 then
  begin
    P := Universe.GetPlanet(FGalaxySelectedPlanet);
    DistLY := Universe.DistanceBetween(Universe.GetCurrentPlanetIndex, FGalaxySelectedPlanet) / 10.0;
    InfoY := FGalaxyInfoPanel.Top + 28;

    DrawTextEx(GameFont, PChar('Name: ' + P.Name),
      Vector2Create(FGalaxyInfoPanel.Left + 8, InfoY), FONT_SIZE, 1, WHITE);
    InfoY += 20;
    DrawTextEx(GameFont, PChar(Format('Distance: %.1f LY', [DistLY])),
      Vector2Create(FGalaxyInfoPanel.Left + 8, InfoY), FONT_SIZE, 1, WHITE);
    InfoY += 20;
    DrawTextEx(GameFont, PChar('Economy: ' + Universe.GetPlanetEconomy(FGalaxySelectedPlanet)),
      Vector2Create(FGalaxyInfoPanel.Left + 8, InfoY), FONT_SIZE, 1, WHITE);
    InfoY += 20;
    DrawTextEx(GameFont, PChar('Gov: ' + Universe.GetPlanetGovernment(FGalaxySelectedPlanet)),
      Vector2Create(FGalaxyInfoPanel.Left + 8, InfoY), FONT_SIZE, 1, WHITE);
    InfoY += 20;
    DrawTextEx(GameFont, PChar('Tech: ' + IntToStr(P.TechLevel)),
      Vector2Create(FGalaxyInfoPanel.Left + 8, InfoY), FONT_SIZE, 1, WHITE);
    InfoY += 20;
    DrawTextEx(GameFont, PChar(Format('Pop: %.1f B', [P.Population / 8.0])),
      Vector2Create(FGalaxyInfoPanel.Left + 8, InfoY), FONT_SIZE, 1, WHITE);
  end;
end;

// ==================== MARKET ====================

procedure TStationTradeScreen.LayoutMarketTab;
var
  PW, PH, CPH: Integer;
  MaxBuy, Qty, Price: Integer;
begin
  PW := (PANEL_W - 20) div 2 - 5;
  PH := 250;

  FMarketPanel.Visible := True;
  FMarketPanel.RelativeLeft := 10;
  FMarketPanel.RelativeTop := 58;
  FMarketPanel.Width := PW;
  FMarketPanel.Height := PH;

  FMarketList.RelativeLeft := 0;
  FMarketList.RelativeTop := 0;
  FMarketList.Width := PW - 8;
  FMarketList.Height := PH - 32;

  FBuyPanel.Visible := True;
  FBuyPanel.RelativeLeft := PW + 20;
  FBuyPanel.RelativeTop := 58;
  FBuyPanel.Width := PW;
  FBuyPanel.Height := PH;

  if (FSelectedGood >= 0) and (FSelectedGood <= Universe.GetTradeGoodCount - 1) then
  begin
    Price := Universe.GetPrice(FSelectedGood);
    Qty := Universe.GetQuantity(FSelectedGood);
    if Price > 0 then MaxBuy := Universe.GetCash div Price
    else MaxBuy := Qty;
    if MaxBuy > Qty then MaxBuy := Qty;
    if MaxBuy < 0 then MaxBuy := 0;
    if FBuyAmount > MaxBuy then FBuyAmount := MaxBuy;

    FBuyGoodLabel.Caption := 'Good: ' + Universe.GetTradeGoodName(FSelectedGood);
    FBuyGoodLabel.RelativeLeft := 0; FBuyGoodLabel.RelativeTop := 0;
    FBuyGoodLabel.Width := PW - 8; FBuyGoodLabel.Height := 18;

    FBuyPriceLabel.Caption := 'Price: ' + FormatPrice(Price) + ' CR';
    FBuyPriceLabel.RelativeLeft := 0; FBuyPriceLabel.RelativeTop := 18;
    FBuyPriceLabel.Width := PW - 8; FBuyPriceLabel.Height := 18;

    FBuyAvailLabel.Caption := 'Available: ' + IntToStr(Qty);
    FBuyAvailLabel.RelativeLeft := 0; FBuyAvailLabel.RelativeTop := 36;
    FBuyAvailLabel.Width := PW - 8; FBuyAvailLabel.Height := 18;

    FBuyCargoLabel.Caption := 'In Cargo: ' + IntToStr(Universe.GetCargoAmount(FSelectedGood));
    FBuyCargoLabel.RelativeLeft := 0; FBuyCargoLabel.RelativeTop := 54;
    FBuyCargoLabel.Width := PW - 8; FBuyCargoLabel.Height := 18;

    FBuySpinner.Visible := True;
    FBuySpinner.RelativeLeft := 2;
    FBuySpinner.RelativeTop := 76;
    FBuySpinner.Width := 110;
    FBuySpinner.Value := FBuyAmount;
    FBuySpinner.MinValue := 0;
    FBuySpinner.MaxValue := MaxBuy;

    FBuyButton.Enabled := FBuySpinner.Value > 0;
    FBuyButton.Visible := True;
    FBuyButton.RelativeLeft := FBuySpinner.Width + 6;
    FBuyButton.RelativeTop := 76;
    FBuyButton.Width := 100; FBuyButton.Height := 24;
    FBuyButton.TextAlignment := TEXT_ALIGN_CENTER;
  end
  else
  begin
    FBuyGoodLabel.Caption := 'Select a good';
    FBuyGoodLabel.RelativeLeft := 0; FBuyGoodLabel.RelativeTop := 0;
    FBuyGoodLabel.Width := PW - 8; FBuyGoodLabel.Height := 18;
    FBuyPriceLabel.Caption := '';
    FBuyAvailLabel.Caption := '';
    FBuyCargoLabel.Caption := '';
    FBuySpinner.Visible := False;
    FBuyButton.Visible := False;
  end;

  CPH := PANEL_H - 54 - PH - 10 - 30;

  FCargoPanel.Visible := True;
  FCargoPanel.RelativeLeft := 10;
  FCargoPanel.RelativeTop := 54 + PH + 10;
  FCargoPanel.Width := PW;
  FCargoPanel.Height := CPH;
  FCargoList.RelativeLeft := 0;
  FCargoList.RelativeTop := 0;
  FCargoList.Width := PW - 8;
  FCargoList.Height := CPH - 32;

  FSellPanel.Visible := True;
  FSellPanel.RelativeLeft := PW + 20;
  FSellPanel.RelativeTop := 54 + PH + 10;
  FSellPanel.Width := PW;
  FSellPanel.Height := CPH;

  FSellInfoLabel.RelativeLeft := 0; FSellInfoLabel.RelativeTop := 0;
  FSellInfoLabel.Width := PW - 8; FSellInfoLabel.Height := 18;
  FSellCargoLabel.RelativeLeft := 0; FSellCargoLabel.RelativeTop := 18;
  FSellCargoLabel.Width := PW - 8; FSellCargoLabel.Height := 18;

  if FSellGood >= 0 then
  begin
    FSellInfoLabel.Caption := 'Good: ' + Universe.GetTradeGoodName(FSellGood);
    FSellCargoLabel.Caption := 'In Cargo: ' + IntToStr(Universe.GetCargoAmount(FSellGood));
    FSellSpinner.Visible := True;
    FSellSpinner.RelativeLeft := 2; FSellSpinner.RelativeTop := 40;
    FSellSpinner.Width := 110;
    FSellSpinner.Value := FSellAmount;
    FSellSpinner.MinValue := 0;
    FSellSpinner.MaxValue := Universe.GetCargoAmount(FSellGood);
    FSellButton.Visible := True;
    FSellButton.RelativeLeft := FSellSpinner.Width + 6; FSellButton.RelativeTop := 40;
    FSellButton.Width := 100; FSellButton.Height := 24;
    FSellButton.TextAlignment := TEXT_ALIGN_CENTER;
  end
  else
  begin
    FSellInfoLabel.Caption := 'Select from cargo';
    FSellCargoLabel.Caption := '';
    FSellSpinner.Visible := False;
    FSellButton.Visible := False;
  end;

  FCashLabel.Caption := 'Cash: ' + FormatCash(Universe.GetCash) + ' CR';
end;

// ==================== FUEL ====================

procedure TStationTradeScreen.LayoutFuelTab;
var
  MaxBuy: Single;
begin
  FFuelPanel.Visible := True;
  FFuelPanel.RelativeLeft := 10;
  FFuelPanel.RelativeTop := 58;
  FFuelPanel.Width := PANEL_W - 20;
  FFuelPanel.Height := PANEL_H - 58 - 30;

  MaxBuy := (MAX_FUEL - Universe.Player.Fuel);
  if MaxBuy > (Universe.GetCash div FUEL_COST) then
    MaxBuy := (Universe.GetCash div FUEL_COST);
  if MaxBuy < 0.0 then MaxBuy := 0.0;

  FFuelInfoLabel.Caption := Format('Fuel: %.1f / 7.0 LY', [Universe.GetFuel]);
  FFuelInfoLabel.RelativeLeft := 0; FFuelInfoLabel.RelativeTop := 0;
  FFuelInfoLabel.Width := PANEL_W - 28; FFuelInfoLabel.Height := 18;

  FFuelCashLabel.Caption := 'Cash: ' + FormatCash(Universe.GetCash) + ' CR';
  FFuelCashLabel.RelativeLeft := 0; FFuelCashLabel.RelativeTop := 18;
  FFuelCashLabel.Width := PANEL_W - 28; FFuelCashLabel.Height := 18;

  FFuelSlider.RelativeLeft := 0; FFuelSlider.RelativeTop := 42;
  FFuelSlider.Width := 110;
  FFuelSlider.MinValue := 0.0;
  FFuelSlider.MaxValue := MaxBuy / 10.0;
  FFuelSlider.Value := MaxBuy / 10.0;

  FFuelBuyButton.RelativeLeft := FFuelSlider.Width + 36; FFuelBuyButton.RelativeTop := 42;
  FFuelBuyButton.Width := 100; FFuelBuyButton.Height := 24;
  FFuelBuyButton.TextAlignment := TEXT_ALIGN_CENTER;

  FFuelCostLabel.Caption := Format('Cost: %s CR per 0.1 LY', [FormatPrice(FUEL_COST)]);
  FFuelCostLabel.RelativeLeft := 0; FFuelCostLabel.RelativeTop := 72;
  FFuelCostLabel.Width := PANEL_W - 28; FFuelCostLabel.Height := 18;

  FFuelBuyButton.Enabled := MaxBuy > 0.0;
  FFuelSlider.Enabled := MaxBuy > 0.0;

  FCashLabel.Caption := 'Cash: ' + FormatCash(Universe.GetCash) + ' CR';
end;

// ==================== STATUS ====================

procedure TStationTradeScreen.LayoutStatusTab;
var
  Planet: TPlanet;
  PH1, PH2, LT: Integer;
begin
  PH1 := 200;
  PH2 := PANEL_H - 58 - PH1 - 10 - 30;

  FPlanetPanel.Visible := True;
  FPlanetPanel.RelativeLeft := 10;
  FPlanetPanel.RelativeTop := 58;
  FPlanetPanel.Width := PANEL_W - 20;
  FPlanetPanel.Height := PH1;
  FPlanetPanel.ClearChildren;
  FPlanetPanel.ClientMargins.SetMargins(0, 0, 0, 0);

  Planet := Universe.GetCurrentPlanet;

  with TLabel.Create(FPlanetPanel) do begin
    Caption := 'Name: ' + Planet.Name;
    RelativeLeft := 4; LT := 28; RelativeTop := LT; Width := PANEL_W - 28; Height := 18;
  end;
  with TLabel.Create(FPlanetPanel) do begin
    Caption := 'Economy: ' + Universe.GetPlanetEconomy(Universe.GetCurrentPlanetIndex);
    RelativeLeft := 4; LT := LT + 20; RelativeTop := LT; Width := PANEL_W - 28; Height := 18;
  end;
  with TLabel.Create(FPlanetPanel) do begin
    Caption := 'Government: ' + Universe.GetPlanetGovernment(Universe.GetCurrentPlanetIndex);
    RelativeLeft := 4; LT := LT + 20; RelativeTop := LT; Width := PANEL_W - 28; Height := 18;
  end;
  with TLabel.Create(FPlanetPanel) do begin
    Caption := 'Tech Level: ' + IntToStr(Planet.TechLevel);
    RelativeLeft := 4; LT := LT + 20; RelativeTop := LT; Width := PANEL_W - 28; Height := 18;
  end;
  with TLabel.Create(FPlanetPanel) do begin
    Caption := Format('Population: %.1f B', [Planet.Population / 8.0]);
    RelativeLeft := 4; LT := LT + 20; RelativeTop := LT; Width := PANEL_W - 28; Height := 18;
  end;
  with TLabel.Create(FPlanetPanel) do begin
    TextWrapMode := TEXT_WRAP_WORD;
    TextAlignment := TEXT_ALIGN_LEFT;
    TextAlignmentVertical := TEXT_ALIGN_TOP;
    Caption := Universe.GetPlanetDescription(Universe.GetCurrentPlanetIndex);
    RelativeLeft := 4; LT := LT + 24; RelativeTop := LT; Width := PANEL_W - 28; Height := 80;
  end;

  FPilotPanel.Visible := True;
  FPilotPanel.RelativeLeft := 10;
  FPilotPanel.RelativeTop := 58 + PH1 + 10;
  FPilotPanel.Width := PANEL_W - 20;
  FPilotPanel.Height := PH2;
  FPilotPanel.ClearChildren;
  FPilotPanel.ClientMargins.SetMargins(0, 0, 0, 0);

  with TLabel.Create(FPilotPanel) do begin
    Caption := 'Cash: ' + FormatCash(Universe.GetCash) + ' CR';
    RelativeLeft := 4; LT := 28; RelativeTop := LT; Width := PANEL_W - 28; Height := 18;
  end;
  with TLabel.Create(FPilotPanel) do begin
    Caption := Format('Fuel: %.1f / 7.0 LY', [Universe.GetFuel]);
    RelativeLeft := 4; LT := LT + 20; RelativeTop := LT; Width := PANEL_W - 28; Height := 18;
  end;
  with TLabel.Create(FPilotPanel) do begin
    Caption := Format('Cargo: %d / %d t', [Universe.GetCargoTotal, Universe.Player.CargoCapacity]);
    RelativeLeft := 4; LT := LT + 20; RelativeTop := LT; Width := PANEL_W - 28; Height := 18;
  end;
  with TLabel.Create(FPilotPanel) do begin
    Caption := 'Rating: ' + Universe.GetRatingName + ' (' + IntToStr(Universe.GetKillCount) + ' kills)';
    RelativeLeft := 4; LT := LT + 20; RelativeTop := LT; Width := PANEL_W - 28; Height := 18;
  end;
  with TLabel.Create(FPilotPanel) do begin
    Caption := 'Ship: ' + Universe.GetPlayerShipDef.Name;
    RelativeLeft := 4; LT := LT + 20; RelativeTop := LT; Width := PANEL_W - 28; Height := 18;
  end;
  with TLabel.Create(FPilotPanel) do begin
    Caption := Format('Passengers: %d / %d', [Universe.GetPassengerCount, Universe.Player.PassengerBerths]);
    RelativeLeft := 4; LT := LT + 20; RelativeTop := LT; Width := PANEL_W - 28; Height := 18;
  end;

  FCashLabel.Caption := 'Cash: ' + FormatCash(Universe.GetCash) + ' CR';
end;

// ==================== SHIPYARD ====================

procedure TStationTradeScreen.LayoutShipyardTab;
var
  I: Integer;
  ShipDef: TShipDefinition;
  TradeIn, Price: Integer;
  S, ItemText: string;
  PW: Integer;
begin
  PW := PANEL_W - 20;
  FShipyardPanel.Visible := True;
  FShipyardPanel.RelativeLeft := 10;
  FShipyardPanel.RelativeTop := 58;
  FShipyardPanel.Width := PW;
  FShipyardPanel.Height := PANEL_H - 58 - 30;

  S := '';
  for I := 0 to ShipDefCount - 1 do
  begin
    ShipDef := ShipDefs[I];
    Price := ShipDef.BasePrice;
    TradeIn := Universe.GetShipTradeInValue;
    if I = Universe.Player.ShipIndex then
      ItemText := '> ' + ShipDef.Name + ' (YOURS)'
    else
      ItemText := ShipDef.Name + '  ' + IntToStr(Price - TradeIn) + ' CR';
    if S <> '' then S := S + ';' + ItemText else S := ItemText;
  end;

  FShipList.Caption := S;
  FShipList.RelativeLeft := 0; FShipList.RelativeTop := 0;
  FShipList.Width := 300; FShipList.Height := 200;

  FShipCurrentLabel.Caption := 'Current: ' + Universe.GetPlayerShipDef.Name;
  FShipCurrentLabel.RelativeLeft := 310; FShipCurrentLabel.RelativeTop := 0;
  FShipCurrentLabel.Width := PW - 320; FShipCurrentLabel.Height := 18;

  FShipInfoLabel.Caption := 'Select a ship to view details';
  FShipInfoLabel.RelativeLeft := 310; FShipInfoLabel.RelativeTop := 22;
  FShipInfoLabel.Width := PW - 320; FShipInfoLabel.Height := 100;

  FShipPriceLabel.Caption := '';
  FShipPriceLabel.RelativeLeft := 310; FShipPriceLabel.RelativeTop := 124;
  FShipPriceLabel.Width := PW - 320; FShipPriceLabel.Height := 18;

  FShipBuyButton.RelativeLeft := 310; FShipBuyButton.RelativeTop := 148;
  FShipBuyButton.Width := 150; FShipBuyButton.Height := 24;
  FShipBuyButton.TextAlignment := TEXT_ALIGN_CENTER;
  FShipBuyButton.Visible := False;

  FCashLabel.Caption := 'Cash: ' + FormatCash(Universe.GetCash) + ' CR';
end;

// ==================== EQUIPMENT ====================

procedure TStationTradeScreen.LayoutEquipmentTab;
var
  I: Integer;
  EqID: TEquipmentType;
  S, ItemText: string;
  PW: Integer;
  Planet: TPlanet;
begin
  PW := PANEL_W - 20;
  FEquipmentPanel.Visible := True;
  FEquipmentPanel.RelativeLeft := 10;
  FEquipmentPanel.RelativeTop := 58;
  FEquipmentPanel.Width := PW;
  FEquipmentPanel.Height := PANEL_H - 58 - 30;

  Planet := Universe.GetCurrentPlanet;
  S := '';
  for I := 0 to Ord(High(TEquipmentType)) do
  begin
    EqID := TEquipmentType(I);
    if EqID = eqNone then Continue;
    if EquipmentDefs[EqID].TechLevel > Planet.TechLevel then Continue;
    ItemText := Format('%-25s  TL%-2d  %6d CR',
      [EquipmentDefs[EqID].Name, EquipmentDefs[EqID].TechLevel, EquipmentDefs[EqID].Price]);
    if S <> '' then S := S + ';' + ItemText else S := ItemText;
  end;
  if S = '' then S := '(no equipment available)';

  FEquipmentList.Caption := S;
  PW := FEquipmentPanel.Width - 8;
  FEquipmentList.RelativeLeft := 0; FEquipmentList.RelativeTop := 0;
  FEquipmentList.Width := PW; FEquipmentList.Height := 200;

  FEquipmentInfoLabel.Caption := 'Select equipment to view details';
  FEquipmentInfoLabel.RelativeLeft := 0; FEquipmentInfoLabel.RelativeTop := 208;
  FEquipmentInfoLabel.Width := PW; FEquipmentInfoLabel.Height := 60;

  FEquipmentPriceLabel.Caption := '';
  FEquipmentPriceLabel.RelativeLeft := 0; FEquipmentPriceLabel.RelativeTop := 272;
  FEquipmentPriceLabel.Width := PW - 160; FEquipmentPriceLabel.Height := 18;

  FEquipmentBuyButton.RelativeLeft := PW - 150; FEquipmentBuyButton.RelativeTop := 270;
  FEquipmentBuyButton.Width := 150; FEquipmentBuyButton.Height := 24;
  FEquipmentBuyButton.TextAlignment := TEXT_ALIGN_CENTER;
  FEquipmentBuyButton.Visible := False;

  FCashLabel.Caption := 'Cash: ' + FormatCash(Universe.GetCash) + ' CR';
end;

// ==================== CONTRACTS ====================

procedure TStationTradeScreen.LayoutContractsTab;
var
  I: Integer;
  P: TPassengerContract;
  S, ItemText: string;
  PW: Integer;
begin
  PW := PANEL_W - 20;
  FContractsPanel.Visible := True;
  FContractsPanel.RelativeLeft := 10;
  FContractsPanel.RelativeTop := 58;
  FContractsPanel.Width := PW;
  FContractsPanel.Height := PANEL_H - 58 - 30;

  Universe.GeneratePassengerContracts(Universe.GetCurrentPlanet.TechLevel, GameClock);

  S := '';
  for I := 0 to Universe.GetPassengerCount - 1 do
  begin
    P := Universe.GetPassenger(I);
    ItemText := Format('%-20s  ->%-12s  Fee:%5d  Adv:%5d',
      [P.Name, Universe.GetPlanetName(P.DestPlanet), P.Fee, P.Advance]);
    if S <> '' then S := S + ';' + ItemText else S := ItemText;
  end;
  if S = '' then S := '(no contracts available)';

  FContractsList.Caption := S;
  PW := FContractsPanel.Width - 8;
  FContractsList.RelativeLeft := 0; FContractsList.RelativeTop := 0;
  FContractsList.Width := PW; FContractsList.Height := 200;

  FContractsInfoLabel.Caption := 'Select a contract to view details';
  FContractsInfoLabel.RelativeLeft := 0; FContractsInfoLabel.RelativeTop := 208;
  FContractsInfoLabel.Width := PW; FContractsInfoLabel.Height := 60;

  FContractsAcceptButton.RelativeLeft := PW - 150; FContractsAcceptButton.RelativeTop := 270;
  FContractsAcceptButton.Width := 150; FContractsAcceptButton.Height := 24;
  FContractsAcceptButton.TextAlignment := TEXT_ALIGN_CENTER;
  FContractsAcceptButton.Visible := False;

  FCashLabel.Caption := 'Cash: ' + FormatCash(Universe.GetCash) + ' CR';
end;

// ==================== EVENT HANDLERS ====================

procedure TStationTradeScreen.OnTabChange(Sender: TObject; Active: Integer);
begin
  FActiveTab := Active;
  FSelectedGood := -1;
  FSellGood := -1;
  FSellAmount := 0;
  BuildMarketList;
  BuildCargoList;
  LayoutTabs;
  FCashLabel.Caption := 'Cash: ' + FormatCash(Universe.GetCash) + ' CR';
end;

procedure TStationTradeScreen.OnMarketSelect(Sender: TObject; Active: Integer);
begin
  FSelectedGood := Active;
  FSellGood := -1;
  FSellAmount := 0;
  if FSelectedGood >= 0 then
  begin
    if Universe.GetQuantity(FSelectedGood) > 0 then FBuyAmount := 1
    else FBuyAmount := 0;
  end;
  LayoutMarketTab;
end;

procedure TStationTradeScreen.OnCargoSelect(Sender: TObject; Active: Integer);
var
  cargoIdx, i: Integer;
begin
  FSellGood := -1;
  FSellAmount := 0;
  if Active >= 0 then
  begin
    cargoIdx := 0;
    for i := 0 to Universe.GetTradeGoodCount - 1 do
    begin
      if Universe.GetCargoAmount(i) > 0 then
      begin
        if cargoIdx = Active then begin FSellGood := i; FSellAmount := 1; Break; end;
        Inc(cargoIdx);
      end;
    end;
  end;
  LayoutMarketTab;
end;

procedure TStationTradeScreen.OnBuyClick(Sender: TObject);
begin
  if (FSelectedGood >= 0) and (FBuyAmount > 0) then
  begin
    Universe.BuyGoods(FSelectedGood, FBuyAmount);
    BuildMarketList; BuildCargoList; LayoutMarketTab;
  end;
end;

procedure TStationTradeScreen.OnSellClick(Sender: TObject);
begin
  if (FSellGood >= 0) and (FSellAmount > 0) then
  begin
    Universe.SellGoods(FSellGood, FSellAmount);
    BuildMarketList; BuildCargoList;
    FSellGood := -1; FSellAmount := 0;
    LayoutMarketTab;
  end;
end;

procedure TStationTradeScreen.OnFuelBuyClick(Sender: TObject);
var
  FuelAmount: Integer;
begin
  FuelAmount := Round(FFuelSlider.Value);
  if FuelAmount > 0 then Universe.BuyFuel(FuelAmount * 10);
  LayoutFuelTab;
end;

procedure TStationTradeScreen.OnWindowClose(Sender: TObject);
begin
  FGalaxyRender := False;
  FConfirmDialog.Show('Undock', 'Undock from the station ' + FStationName + '?', 'Yes;No');
end;

procedure TStationTradeScreen.OnUndockConfirm(Sender: TObject; Button: Integer);
begin
  if Button = 1 then FNeedUndock := True;
  FGalaxyRender := True;
end;

procedure TStationTradeScreen.OnBuySpinnerChange(Sender: TObject; Value: Integer);
begin
  FBuyAmount := Value;
  FBuyButton.Enabled := FBuyAmount > 0;
end;

procedure TStationTradeScreen.OnSellSpinnerChange(Sender: TObject; Value: Integer);
begin
  FSellAmount := Value;
end;

procedure TStationTradeScreen.OnShipSelect(Sender: TObject; Active: Integer);
var
  ShipDef: TShipDefinition;
  TradeIn, Price: Integer;
begin
  FSelectedShip := Active;
  if (FSelectedShip >= 0) and (FSelectedShip < ShipDefCount) then
  begin
    ShipDef := ShipDefs[FSelectedShip];
    TradeIn := Universe.GetShipTradeInValue;
    Price := ShipDef.BasePrice;
    FShipInfoLabel.Caption :=
      ShipDef.Name + LineEnding + LineEnding +
      'Shield: ' + IntToStr(Round(ShipDef.MaxShield)) + LineEnding +
      'Hull: ' + IntToStr(Round(ShipDef.MaxHull)) + LineEnding +
      'Speed: ' + IntToStr(Round(ShipDef.MaxSpeed)) + LineEnding +
      'Cargo: ' + IntToStr(ShipDef.CargoCapacity) + 't' + LineEnding +
      'Missiles: ' + IntToStr(ShipDef.MissilePylons) + LineEnding +
      LineEnding + ShipDef.Description;
    if FSelectedShip = Universe.Player.ShipIndex then
    begin
      FShipPriceLabel.Caption := 'This is your current ship';
      FShipBuyButton.Visible := False;
    end
    else
    begin
      FShipPriceLabel.Caption := 'Price: ' + IntToStr(Price - TradeIn) + ' CR  (Trade-in: ' + IntToStr(TradeIn) + ' CR)';
      FShipBuyButton.Visible := True;
    end;
  end;
end;

procedure TStationTradeScreen.OnShipBuyClick(Sender: TObject);
begin
  if (FSelectedShip >= 0) and (FSelectedShip < ShipDefCount) then
  begin
    if Universe.BuyShip(FSelectedShip) then
    begin
      LayoutShipyardTab;
      FCashLabel.Caption := 'Cash: ' + FormatCash(Universe.GetCash) + ' CR';
    end;
  end;
end;

procedure TStationTradeScreen.OnEquipmentSelect(Sender: TObject; Active: Integer);
var
  I, EqIndex: Integer;
  EqID: TEquipmentType;
  Planet: TPlanet;
begin
  FSelectedEquipment := -1;
  EqIndex := 0;
  Planet := Universe.GetCurrentPlanet;
  for I := 0 to Ord(High(TEquipmentType)) do
  begin
    EqID := TEquipmentType(I);
    if EqID = eqNone then Continue;
    if EquipmentDefs[EqID].TechLevel > Planet.TechLevel then Continue;
    if EqIndex = Active then begin FSelectedEquipment := I; Break; end;
    Inc(EqIndex);
  end;
  if FSelectedEquipment >= 0 then
  begin
    EqID := TEquipmentType(FSelectedEquipment);
    FEquipmentInfoLabel.Caption := EquipmentDefs[EqID].Description;
    FEquipmentPriceLabel.Caption := 'Price: ' + IntToStr(EquipmentDefs[EqID].Price) + ' CR  |  Cash: ' + FormatCash(Universe.GetCash) + ' CR';
    FEquipmentBuyButton.Visible := True;
  end;
end;

procedure TStationTradeScreen.OnEquipmentBuyClick(Sender: TObject);
begin
  if FSelectedEquipment >= 0 then
  begin
    if Universe.BuyEquipment(TEquipmentType(FSelectedEquipment)) then
    begin
      LayoutEquipmentTab;
      FCashLabel.Caption := 'Cash: ' + FormatCash(Universe.GetCash) + ' CR';
    end;
  end;
end;

procedure TStationTradeScreen.OnContractSelect(Sender: TObject; Active: Integer);
var
  P: TPassengerContract;
begin
  FSelectedContract := -1;
  if (Active >= 0) and (Active < Universe.GetPassengerCount) then
  begin
    FSelectedContract := Active;
    P := Universe.GetPassenger(Active);
    FContractsInfoLabel.Caption :=
      P.Name + ' (' + P.Species + ')' + LineEnding +
      'Destination: ' + Universe.GetPlanetName(P.DestPlanet) + LineEnding +
      'Fee: ' + IntToStr(P.Fee) + ' CR  |  Advance: ' + IntToStr(P.Advance) + ' CR' + LineEnding +
      'Risk: ' + IntToStr(P.Risk);
    FContractsAcceptButton.Visible := True;
  end;
end;

procedure TStationTradeScreen.OnContractAcceptClick(Sender: TObject);
begin
  if FSelectedContract >= 0 then LayoutContractsTab;
end;

// ==================== RENDER & UPDATE ====================

procedure TStationTradeScreen.DrawBackground;
var
  HangarTransform: TMatrix;
  bgColor: TColor;
  RotQuat: TQuaternion;
  BasePos, BaseTarget: TVector3;
begin
  bgColor := ColorCreate(10, 10, 30, 255);
  R3D_ENVIRONMENT_SET('background.color', bgColor);
  R3D_ENVIRONMENT_SET('background.energy', 0.5);
  R3D_ENVIRONMENT_SET('ambient.color', bgColor);
  R3D_ENVIRONMENT_SET('ambient.energy', 0.6);

  RotQuat := QuaternionFromEuler(0, FHangarAngle, 0);
  HangarTransform := QuaternionToMatrix(RotQuat);
  BasePos := Vector3Create(9.33, 59.27, 14.73);
  BaseTarget := Vector3Create(10.32, 59.12, 14.75);
  FHangarCamera.position := Vector3RotateByQuaternion(BasePos, RotQuat);
  FHangarCamera.target := Vector3RotateByQuaternion(BaseTarget, RotQuat);

  R3D_Begin(FHangarCamera);
  R3D_DrawModelPro(FHangarModel, HangarTransform);
  R3D_End();
end;

procedure TStationTradeScreen.Update(DeltaTime: Single);
begin
  UpdateMusicStream(FStationSound);
  FHangarAngle := FHangarAngle + DeltaTime * 0.05;
  FWindowBox.Caption := FStationName + ' - Trading Post. ' + ClockToString(GameClock);
end;

procedure TStationTradeScreen.Render;
begin
  DrawBackground;
  FManager.Run;
  if FActiveTab = TRADE_TAB_GALAXYMAP then
    DrawGalaxyMap;
end;

end.
