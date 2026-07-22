unit uStationTrade;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, raylib, raymath, raygui, global, EliteUniverse, r3d,
  rlgui.layout, rlgui.components, uequipment;

const
  TRADE_TAB_MARKET = 0;
  TRADE_TAB_FUEL = 1;
  TRADE_TAB_STATUS = 2;
  TRADE_TAB_SHIPYARD = 3;
  TRADE_TAB_EQUIPMENT = 4;
  TRADE_TAB_CONTRACTS = 5;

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

  { TStationTradeScreen }

  TStationTradeScreen = class
  private
    FManager: TGuiManager;

    FWindowBox: TWindowBox;
    FTabBar: TTabBar;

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

    FFuelPanel: TPanel;
    FFuelInfoLabel: TLabel;
    FFuelSpinner: TSpinner;
    FFuelBuyButton: TButton;
    FFuelCostLabel: TLabel;
    FFuelCashLabel: TLabel;

    FShipyardPanel: TPanel;
    FShipList: TListView;
    FShipInfoLabel: TLabel;
    FShipPriceLabel: TLabel;
    FShipBuyButton: TButton;
    FShipCurrentLabel: TLabel;
    FSelectedShip: Integer;

    FEquipmentPanel: TPanel;
    FEquipmentList: TListView;
    FEquipmentInfoLabel: TLabel;
    FEquipmentPriceLabel: TLabel;
    FEquipmentBuyButton: TButton;
    FSelectedEquipment: Integer;

    FContractsPanel: TPanel;
    FContractsList: TListView;
    FContractsInfoLabel: TLabel;
    FContractsAcceptButton: TButton;
    FSelectedContract: Integer;

    FPlanetPanel: TPanel;
    FPilotPanel: TPanel;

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

    procedure LayoutTabs;
    procedure LayoutMarketTab;
    procedure LayoutFuelTab;
    procedure LayoutStatusTab;
    procedure LayoutShipyardTab;
    procedure LayoutEquipmentTab;
    procedure LayoutContractsTab;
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

  case Universe.GetStationType(0) of
    stCoriolis:    FHangarModel := R3D_LoadModelEx(PAnsiChar('data/models/stations/corr_cor.glb'), R3D_IMPORT_MESH_DATA);
    stDodecahedron: FHangarModel := R3D_LoadModelEx(PAnsiChar('data/models/stations/corr_dodo.glb'), R3D_IMPORT_MESH_DATA);
    stIcosahedron: FHangarModel := R3D_LoadModelEx(PAnsiChar('data/models/stations/corr_ico.glb'), R3D_IMPORT_MESH_DATA);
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
  SetMusicVolume(FStationSound, 0.4);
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
  FTabBar.Caption := 'Market;Fuel;Status;Shipyard;Equipment;Contracts';
  FTabBar.OnChange := @OnTabChange;

  FUndockLabel := TLabel.Create(FWindowBox);
  FUndockLabel.RelativeLeft := 0;
  FUndockLabel.RelativeTop := PANEL_H - 26;
  FUndockLabel.Width := PANEL_W;
  FUndockLabel.Height := 20;
  FUndockLabel.Caption := 'Press [E] to undock';
  FUndockLabel.TextAlignment := TEXT_ALIGN_CENTER;

  FCashLabel := TLabel.Create(FWindowBox);
  FCashLabel.RelativeLeft := 10;
  FCashLabel.RelativeTop := PANEL_H - 26;
  FCashLabel.Width := PANEL_W;
  FCashLabel.Height := 20;
  FCashLabel.TextAlignment := TEXT_ALIGN_LEFT;
  FCashLabel.Caption := 'Cash: ' + FormatCash(Universe.GetCash) + ' CR';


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

  FBuySpinner := TSpinner.Create(FBuyPanel);  //TSliderBar.Create(FBuyPanel);
  FBuySpinner.OnChange  := @OnBuySpinnerChange;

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

  FFuelPanel := TPanel.Create(FWindowBox);
  FFuelPanel.Visible := False;
  FFuelPanel.Caption := 'FUEL STATION';
  FFuelInfoLabel := TLabel.Create(FFuelPanel);
  FFuelSpinner := TSpinner.Create(FFuelPanel);
  FFuelBuyButton := TButton.Create(FFuelPanel);
  FFuelBuyButton.Caption := 'Buy Fuel';
  FFuelBuyButton.OnButtonClick := @OnFuelBuyClick;
  FFuelCostLabel := TLabel.Create(FFuelPanel);
  FFuelCashLabel := TLabel.Create(FFuelPanel);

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
  end;

end;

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

    FBuyButton.Visible := True;
    FBuyButton.RelativeLeft :=  FBuySpinner.Width + 6 ; FBuyButton.RelativeTop := 76;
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

{  FBuyPanel.Visible := True;
  FBuyPanel.RelativeLeft := PW + 20;
  FBuyPanel.RelativeTop := 58;
  FBuyPanel.Width := PW;
  FBuyPanel.Height := PH; }


  FSellPanel.Visible := True;
  FSellPanel.RelativeLeft := PW + 20;
  FSellPanel.RelativeTop := 54 + PH + 10;
  FSellPanel.Width := PW;
  FSellPanel.Height := CPH;

  //SELL_W := PW;//PANEL_W - 520 - 10;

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
end;

procedure TStationTradeScreen.LayoutFuelTab;
var
  MaxBuy: Integer;
begin
  FFuelPanel.Visible := True;
  FFuelPanel.RelativeLeft := 10;
  FFuelPanel.RelativeTop := 58;
  FFuelPanel.Width := PANEL_W - 20;
  FFuelPanel.Height := PANEL_H - 58 - 30;

  MaxBuy := MAX_FUEL - Universe.Player.Fuel;
  if MaxBuy > (Universe.GetCash div FUEL_COST) then
    MaxBuy := Universe.GetCash div FUEL_COST;
  if MaxBuy < 0 then MaxBuy := 0;

  FFuelInfoLabel.Caption := Format('Fuel: %.1f / 7.0 LY', [Universe.GetFuel]);
  FFuelInfoLabel.RelativeLeft := 0; FFuelInfoLabel.RelativeTop := 0;
  FFuelInfoLabel.Width := PANEL_W - 28; FFuelInfoLabel.Height := 18;

  FFuelCashLabel.Caption := 'Cash: ' + FormatCash(Universe.GetCash) + ' CR';
  FFuelCashLabel.RelativeLeft := 0; FFuelCashLabel.RelativeTop := 18;
  FFuelCashLabel.Width := PANEL_W - 28; FFuelCashLabel.Height := 18;

  FFuelSpinner.RelativeLeft := 0; FFuelSpinner.RelativeTop := 42;
  FFuelSpinner.Width := 110;
  FFuelSpinner.MinValue := 0;
  FFuelSpinner.MaxValue := MaxBuy;
  FFuelSpinner.Value := MaxBuy;

  FFuelBuyButton.RelativeLeft := FFuelSpinner.Width + 6; FFuelBuyButton.RelativeTop := 42;
  FFuelBuyButton.Width := 100; FFuelBuyButton.Height := 24;
  FFuelBuyButton.TextAlignment := TEXT_ALIGN_CENTER;

  FFuelCostLabel.Caption := Format('Cost: %s CR per 0.1 LY', [FormatPrice(FUEL_COST)]);
  FFuelCostLabel.RelativeLeft := 0; FFuelCostLabel.RelativeTop := 72;
  FFuelCostLabel.Width := PANEL_W - 28; FFuelCostLabel.Height := 18;
end;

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
    RelativeLeft := 4;

    LT := 24 + 4;
    RelativeTop := LT;
    Width := PANEL_W - 28;
    Height := 18;
  end;

  with TLabel.Create(FPlanetPanel) do begin
    Caption := 'Economy: ' + Universe.GetPlanetEconomy(Universe.GetCurrentPlanetIndex);
    RelativeLeft := 4;
    LT :=  LT + 20;
    RelativeTop := LT;
    Width := PANEL_W - 28;
    Height := 18;
  end;

  with TLabel.Create(FPlanetPanel) do begin
    Caption := 'Government: ' + Universe.GetPlanetGovernment(Universe.GetCurrentPlanetIndex);
    RelativeLeft := 4;
    LT :=  LT + 20;
    RelativeTop := LT;
    Width := PANEL_W - 28;
    Height := 18;
  end;

  with TLabel.Create(FPlanetPanel) do begin
    Caption := 'Tech Level: ' + IntToStr(Planet.TechLevel);
    RelativeLeft := 4;
    LT :=  LT + 20;
    RelativeTop := LT;
    Width := PANEL_W - 28;
    Height := 18;
  end;

  with TLabel.Create(FPlanetPanel) do begin
    Caption := Format('Population: %.1f B', [Planet.Population / 8.0]);
    RelativeLeft := 4;
    LT :=  LT + 20;
    RelativeTop := LT;
    Width := PANEL_W - 28;
    Height := 18;
  end;

  with TLabel.Create(FPlanetPanel) do begin
    TextWrapMode := TEXT_WRAP_WORD;
    TextAlignment := TEXT_ALIGN_LEFT;
    TextAlignmentVertical := TEXT_ALIGN_TOP;
    Caption := Universe.GetPlanetDescription(Universe.GetCurrentPlanetIndex);
    RelativeLeft := 4;
    LT :=  LT + 24;
    RelativeTop := LT ;
    Width := PANEL_W - 28;
    Height := 80;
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
    RelativeLeft := 4;
    LT := 24 + 4;
    RelativeTop := LT;
    Width := PANEL_W - 28;
    Height := 18;
  end;

  with TLabel.Create(FPilotPanel) do begin
    Caption := Format('Fuel: %.1f / 7.0 LY', [Universe.GetFuel]);
    RelativeLeft := 4;
    LT :=  LT + 20;
    RelativeTop := LT;
    Width := PANEL_W - 28;
    Height := 18;
  end;

  with TLabel.Create(FPilotPanel) do begin
    Caption := Format('Cargo: %d / %d t', [Universe.GetCargoTotal, Universe.Player.CargoCapacity]);
    RelativeLeft := 4;
    LT :=  LT + 20;
    RelativeTop := LT;
    Width := PANEL_W - 28;
    Height := 18;
  end;

  with TLabel.Create(FPilotPanel) do begin
    Caption := 'Rating: ' + Universe.GetRatingName + ' (' + IntToStr(Universe.GetKillCount) + ' kills)';
    RelativeLeft := 4;
    LT :=  LT + 20;
    RelativeTop := LT;
    Width := PANEL_W - 28;
    Height := 18;
  end;

  with TLabel.Create(FPilotPanel) do begin
    Caption := 'Ship: ' + Universe.GetPlayerShipDef.Name;
    RelativeLeft := 4;
    LT :=  LT + 20;
    RelativeTop := LT;
    Width := PANEL_W - 28;
    Height := 18;
  end;

  with TLabel.Create(FPilotPanel) do begin
    Caption := Format('Passengers: %d / %d', [Universe.GetPassengerCount, Universe.Player.PassengerBerths]);
    RelativeLeft := 4;
    LT :=  LT + 20;
    RelativeTop := LT;
    Width := PANEL_W - 28;
    Height := 18;
  end;
end;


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

  // Список кораблей — левая половина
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

    if S <> '' then S := S + ';' + ItemText
    else S := ItemText;
  end;
  FShipList.Caption := S;
  FShipList.RelativeLeft := 0;
  FShipList.RelativeTop := 0;
  FShipList.Width := 300;
  FShipList.Height := 200;

  // Правая часть — инфо о корабле
  FShipCurrentLabel.Caption := 'Current: ' + Universe.GetPlayerShipDef.Name;
  FShipCurrentLabel.RelativeLeft := 310;
  FShipCurrentLabel.RelativeTop := 0;
  FShipCurrentLabel.Width := PW - 320;
  FShipCurrentLabel.Height := 18;

  FShipInfoLabel.Caption := 'Select a ship to view details';
  FShipInfoLabel.RelativeLeft := 310;
  FShipInfoLabel.RelativeTop := 22;
  FShipInfoLabel.Width := PW - 320;
  FShipInfoLabel.Height := 100;

  FShipPriceLabel.Caption := '';
  FShipPriceLabel.RelativeLeft := 310;
  FShipPriceLabel.RelativeTop := 124;
  FShipPriceLabel.Width := PW - 320;
  FShipPriceLabel.Height := 18;

  FShipBuyButton.RelativeLeft := 310;
  FShipBuyButton.RelativeTop := 148;
  FShipBuyButton.Width := 150;
  FShipBuyButton.Height := 24;
  FShipBuyButton.TextAlignment := TEXT_ALIGN_CENTER;
  FShipBuyButton.Visible := False;
end;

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

    if S <> '' then S := S + ';' + ItemText
    else S := ItemText;
  end;
  if S = '' then S := '(no equipment available)';
  FEquipmentList.Caption := S;

  FEquipmentList.RelativeLeft := 0;
  FEquipmentList.RelativeTop := 0;
  FEquipmentList.Width := PW;
  FEquipmentList.Height := 200;

  FEquipmentInfoLabel.Caption := 'Select equipment to view details';
  FEquipmentInfoLabel.RelativeLeft := 0;
  FEquipmentInfoLabel.RelativeTop := 208;
  FEquipmentInfoLabel.Width := PW;
  FEquipmentInfoLabel.Height := 60;

  FEquipmentPriceLabel.Caption := '';
  FEquipmentPriceLabel.RelativeLeft := 0;
  FEquipmentPriceLabel.RelativeTop := 272;
  FEquipmentPriceLabel.Width := PW - 160;
  FEquipmentPriceLabel.Height := 18;

  FEquipmentBuyButton.RelativeLeft := PW - 150;
  FEquipmentBuyButton.RelativeTop := 270;
  FEquipmentBuyButton.Width := 150;
  FEquipmentBuyButton.Height := 24;
  FEquipmentBuyButton.TextAlignment := TEXT_ALIGN_CENTER;
  FEquipmentBuyButton.Visible := False;
end;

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

    if S <> '' then S := S + ';' + ItemText
    else S := ItemText;
  end;
  if S = '' then S := '(no contracts available)';
  FContractsList.Caption := S;

  FContractsList.RelativeLeft := 0;
  FContractsList.RelativeTop := 0;
  FContractsList.Width := PW;
  FContractsList.Height := 200;

  FContractsInfoLabel.Caption := 'Select a contract to view details';
  FContractsInfoLabel.RelativeLeft := 0;
  FContractsInfoLabel.RelativeTop := 208;
  FContractsInfoLabel.Width := PW;
  FContractsInfoLabel.Height := 60;

  FContractsAcceptButton.RelativeLeft := PW - 150;
  FContractsAcceptButton.RelativeTop := 270;
  FContractsAcceptButton.Width := 150;
  FContractsAcceptButton.Height := 24;
  FContractsAcceptButton.TextAlignment := TEXT_ALIGN_CENTER;
  FContractsAcceptButton.Visible := False;
end;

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
        if cargoIdx = Active then begin
          FSellGood := i;
          FSellAmount := 1;
          Break;
        end;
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
    BuildMarketList;
    BuildCargoList;
    LayoutMarketTab;
  end;
end;

procedure TStationTradeScreen.OnSellClick(Sender: TObject);
begin
  if (FSellGood >= 0) and (FSellAmount > 0) then
  begin
    Universe.SellGoods(FSellGood, FSellAmount);
    BuildMarketList;
    BuildCargoList;
    FSellGood := -1;
    FSellAmount := 0;
    LayoutMarketTab;
  end;
end;

procedure TStationTradeScreen.OnFuelBuyClick(Sender: TObject);
var
  FuelAmount: Integer;
begin
  FuelAmount := Round(FFuelSpinner.Value);
  if FuelAmount > 0 then
    Universe.BuyFuel(FuelAmount);
end;

procedure TStationTradeScreen.OnWindowClose(Sender: TObject);
begin
  FConfirmDialog.Show('Undock', 'Undock from the station ' + FStationName + '?', 'Yes;No');
end;

procedure TStationTradeScreen.OnUndockConfirm(Sender: TObject; Button: Integer);
begin
  if Button = 1 then
    FNeedUndock := True;
end;

procedure TStationTradeScreen.OnBuySpinnerChange(Sender: TObject; Value: Integer);
begin
  FBuyAmount := Value;
end;

procedure TStationTradeScreen.OnSellSpinnerChange(Sender: TObject;
  Value: Integer);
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
      ShipDef.Name + LineEnding +
      LineEnding +
      'Shield: ' + IntToStr(Round(ShipDef.MaxShield)) + LineEnding +
      'Hull: ' + IntToStr(Round(ShipDef.MaxHull)) + LineEnding +
      'Speed: ' + IntToStr(Round(ShipDef.MaxSpeed)) + LineEnding +
      'Cargo: ' + IntToStr(ShipDef.CargoCapacity) + 't' + LineEnding +
      'Missiles: ' + IntToStr(ShipDef.MissilePylons) + LineEnding +
      LineEnding +
      ShipDef.Description;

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

    if EqIndex = Active then
    begin
      FSelectedEquipment := I;
      Break;
    end;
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
  // Contract already added when generated — just refresh
  if FSelectedContract >= 0 then
  begin
    LayoutContractsTab;
  end;
end;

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
end;

procedure TStationTradeScreen.Render;
begin
  DrawBackground;
  FManager.Run;
end;

end.
