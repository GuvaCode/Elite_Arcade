unit rlgui.components;

{$mode ObjFPC}{$H+}

interface

uses
  raylib, raygui, Classes, SysUtils, rlgui.layout;

type
  TBooleanEvent = procedure(Sender: TObject; Toggle: Boolean) of object;
  TIntegerEvent = procedure(Sender: TObject; Active: Integer) of object;
  TSingleEvent = procedure(Sender: TObject; Value: Single) of object;
  TNotifyEvent = procedure(Sender: TObject) of object;

  { TWindowBox }
  TWindowBox = class(TControl)
  private
    FOnClose: TNotifyEvent;
    FDraggable: Boolean;
    FDragging: Boolean;
    FDragOffset: TVector2;
  protected
    procedure Paint; override;
  public
    constructor Create(AParent: TControl = nil);
    property OnClose: TNotifyEvent read FOnClose write FOnClose;
    property Draggable: Boolean read FDraggable write FDraggable;
  end;

  { TPanel }
  TPanel = class(TControl)
  protected
    procedure Paint; override;
  public
    constructor Create(AParent: TControl = nil);
  end;

  { TLabel }
  TLabel = class(TControl)
  protected
    procedure Paint; override;
  public
    constructor Create(AParent: TControl = nil);
  end;

  { TButton }
  TButton = class(TControl)
  private
    FOnButtonClick: TNotifyEvent;
  protected
    procedure Paint; override;
  public
    constructor Create(AParent: TControl = nil);
    property OnButtonClick: TNotifyEvent read FOnButtonClick write FOnButtonClick;
  end;

  { TLabelButton }
  TLabelButton = class(TControl)
  private
    FOnButtonClick: TNotifyEvent;
  protected
    procedure Paint; override;
  public
    constructor Create(AParent: TControl = nil);
    property OnButtonClick: TNotifyEvent read FOnButtonClick write FOnButtonClick;
  end;

  { TToggle }
  TToggle = class(TControl)
  private
    FOnToggleClick: TBooleanEvent;
    FToggle: Boolean;
  protected
    procedure Paint; override;
  public
    constructor Create(AParent: TControl = nil);
    property OnToggleClick: TBooleanEvent read FOnToggleClick write FOnToggleClick;
    property Toggle: Boolean read FToggle write FToggle;
  end;

  { TToggleGroup }
  TToggleGroup = class(TControl)
  private
    FActiveToggle: Integer;
    FOnToggleClick: TIntegerEvent;
  protected
    procedure Paint; override;
  public
    constructor Create(AParent: TControl = nil);
    property OnToggleClick: TIntegerEvent read FOnToggleClick write FOnToggleClick;
    property ActiveToggle: Integer read FActiveToggle write FActiveToggle;
  end;

  { TCheckBox }
  TCheckBox = class(TControl)
  private
    FChecked: Boolean;
    FOnChecked: TBooleanEvent;
  protected
    procedure Paint; override;
  public
    constructor Create(AParent: TControl = nil);
    property OnChecked: TBooleanEvent read FOnChecked write FOnChecked;
    property Checked: Boolean read FChecked write FChecked;
  end;

  { TComboBox }
  TComboBox = class(TControl)
  private
    FActive: Integer;
    FOnChange: TIntegerEvent;
  protected
    procedure Paint; override;
  public
    constructor Create(AParent: TControl = nil);
    property OnChange: TIntegerEvent read FOnChange write FOnChange;
    property Active: Integer read FActive write FActive;
  end;

  { TDropdownBox }
  TDropdownBox = class(TControl)
  private
    FActive: Integer;
    FEditMode: Boolean;
    FOnChange: TIntegerEvent;
  protected
    procedure Paint; override;
  public
    constructor Create(AParent: TControl = nil);
    property OnChange: TIntegerEvent read FOnChange write FOnChange;
    property Active: Integer read FActive write FActive;
  end;

  { TSpinner }
  TSpinner = class(TControl)
  private
    FMaxValue: Integer;
    FMinValue: Integer;
    FValue: Integer;
    FEditMode: Boolean;
    FOnChange: TIntegerEvent;
  protected
    procedure Paint; override;
  public
    constructor Create(AParent: TControl = nil);
    property OnChange: TIntegerEvent read FOnChange write FOnChange;
    property Value: Integer read FValue write FValue;
    property MaxValue: Integer read FMaxValue write FMaxValue;
    property MinValue: Integer read FMinValue write FMinValue;
    property EditMode: Boolean read FEditMode write FEditMode;
  end;

  { TValueBox }
  TValueBox = class(TControl)
  private
    FMaxValue: Integer;
    FMinValue: Integer;
    FValue: Integer;
    FEditMode: Boolean;
    FOnChange: TIntegerEvent;
  protected
    procedure Paint; override;
  public
    constructor Create(AParent: TControl = nil);
    property OnChange: TIntegerEvent read FOnChange write FOnChange;
    property Value: Integer read FValue write FValue;
    property MaxValue: Integer read FMaxValue write FMaxValue;
    property MinValue: Integer read FMinValue write FMinValue;
    property EditMode: Boolean read FEditMode write FEditMode;
  end;

  { TTextBox }
  TTextBox = class(TControl)
  private
    FEditMode: Boolean;
    FOnChange: TNotifyEvent;
    FTextSize: Integer;
    FText: array[0..511] of AnsiChar;
    function GetText: PAnsiChar;
    function GetEditMode: Boolean;
    procedure SetEditMode(AValue: Boolean);
  protected
    procedure Paint; override;
  public
    constructor Create(AParent: TControl = nil);
    property OnChange: TNotifyEvent read FOnChange write FOnChange;
    property TextSize: Integer read FTextSize write FTextSize;
    property Text: PAnsiChar read GetText;
    property EditMode: Boolean read GetEditMode write SetEditMode;
  end;

  { TSlider }
  TSlider = class(TControl)
  private
    FCaptionRight: String;
    FMaxValue: Single;
    FMinValue: Single;
    FOnSliderChange: TSingleEvent;
    FValue: Single;
  protected
    procedure Paint; override;
  public
    constructor Create(AParent: TControl = nil);
    property OnSliderChange: TSingleEvent read FOnSliderChange write FOnSliderChange;
    property MinValue: Single read FMinValue write FMinValue;
    property MaxValue: Single read FMaxValue write FMaxValue;
    property Value: Single read FValue write FValue;
    property CaptionRight: String read FCaptionRight write FCaptionRight;
  end;

  { TSliderBar }
  TSliderBar = class(TControl)
  private
    FCaptionRight: String;
    FMaxValue: Single;
    FMinValue: Single;
    FOnSliderChange: TSingleEvent;
    FValue: Single;
  protected
    procedure Paint; override;
  public
    constructor Create(AParent: TControl = nil);
    property OnSliderChange: TSingleEvent read FOnSliderChange write FOnSliderChange;
    property MinValue: Single read FMinValue write FMinValue;
    property MaxValue: Single read FMaxValue write FMaxValue;
    property Value: Single read FValue write FValue;
    property CaptionRight: String read FCaptionRight write FCaptionRight;
    ///property Enable: Boolean read
  end;

  { TMessageBox }
  TMessageBox = class(TControl)
  private
    FTitle: string;
    FMessage: string;
    FButtons: string;
    FBtnActive: Integer;
    FResult: Integer;
    FVisible: Boolean;
    FOnResult: TIntegerEvent;
  protected
    procedure Paint; override;
  public
    constructor Create(AParent: TControl = nil);
    procedure Show(const ATitle, AMessage, AButtons: string);
    property Title: string read FTitle write FTitle;
    property Message: string read FMessage write FMessage;
    property Buttons: string read FButtons write FButtons;
    property BtnActive: Integer read FBtnActive;
    property Result: Integer read FResult;
    property Visible: Boolean read FVisible write FVisible;
    property OnResult: TIntegerEvent read FOnResult write FOnResult;
  end;

  { TProgressBar }
  TProgressBar = class(TControl)
  private
    FCaptionRight: String;
    FMaxValue: Single;
    FMinValue: Single;
    FValue: Single;
  protected
    procedure Paint; override;
  public
    constructor Create(AParent: TControl = nil);
    property MinValue: Single read FMinValue write FMinValue;
    property MaxValue: Single read FMaxValue write FMaxValue;
    property Value: Single read FValue write FValue;
    property CaptionRight: String read FCaptionRight write FCaptionRight;
  end;

  { TStatusBar }
  TStatusBar = class(TControl)
  protected
    procedure Paint; override;
  public
    constructor Create(AParent: TControl = nil);
  end;

  { TDummyRec }
  TDummyRec = class(TControl)
  protected
    procedure Paint; override;
  public
    constructor Create(AParent: TControl = nil);
  end;

  { TLine }
  TLine = class(TControl)
  protected
    procedure Paint; override;
  public
    constructor Create(AParent: TControl = nil);
  end;

  { TListView }
  TListView = class(TControl)
  private
    FActive: Integer;
    FScrollIndex: Integer;
    FOnChange: TIntegerEvent;
  protected
    procedure Paint; override;
  public
    constructor Create(AParent: TControl = nil);
    property OnChange: TIntegerEvent read FOnChange write FOnChange;
    property ScrollIndex: Integer read FScrollIndex;
    property Active: Integer read FActive write FActive;
  end;

  { TTabBar }
  TTabBar = class(TControl)
  private
    FActive: Integer;
    FCount: Integer;
    FTabWidth: Integer;
    FOnChange: TIntegerEvent;
    function GetTabWidth: Integer;
    procedure SetTabWidth(AValue: Integer);
  protected
    procedure Paint; override;
  public
    constructor Create(AParent: TControl = nil);
    property OnChange: TIntegerEvent read FOnChange write FOnChange;
    property Active: Integer read FActive write FActive;
    property TabWidth: Integer read GetTabWidth write SetTabWidth;
  end;

  { TScrollPanel }
  TScrollPanel = class(TControl)
  private
    FScroll: TVector2;
    FView: TRectangle;
  protected
    procedure Paint; override;
  public
    constructor Create(AParent: TControl = nil);
    property Scroll: TVector2 read FScroll write FScroll;
  end;

  { TGrid }
  TGrid = class(TControl)
  private
    FMouseCell: TVector2;
    FOnMouseCell: procedure(Sender: TObject; Value: TVector2) of object;
    FSpacing: Single;
    FSubdivs: Integer;
  protected
    procedure Paint; override;
  public
    constructor Create(AParent: TControl = nil);
    property Spacing: Single read FSpacing write FSpacing;
    property Subdivs: Integer read FSubdivs write FSubdivs;
  end;

implementation

const
  RESULT_NONE    = 0;
  RESULT_PRESSED = 1;
  RESULT_CHANGED = 2;

{ TMessageBox }

constructor TMessageBox.Create(AParent: TControl);
begin
  inherited Create(AParent);
  Width := 320;
  Height := 120;
  FBtnActive := -1;
  FResult := 0;
  FVisible := False;
  FModal := True;
end;

procedure TMessageBox.Show(const ATitle, AMessage, AButtons: string);
begin
  FTitle := ATitle;
  FMessage := AMessage;
  FButtons := AButtons;
  FBtnActive := -1;
  FResult := 0;
  FVisible := True;
  GuiLock;
end;

procedure TMessageBox.Paint;
var
  R: TRectangle;
begin
  if not FVisible then Exit;

  GuiUnlock;

  Left := (GetScreenWidth - Width) div 2;
  Top := (GetScreenHeight - Height) div 2;

  R := RectangleCreate(Left, Top, Width, Height);
  FBtnActive := -1;
  FResult := GuiMessageBox(R, PAnsiChar(FTitle), PAnsiChar(FMessage), PAnsiChar(FButtons), @FBtnActive);

  if (FResult = RESULT_PRESSED) then
  begin
    FVisible := False;
    GuiUnlock;
    if Assigned(FOnResult) then FOnResult(Self, FBtnActive);
  end
  else
    GuiLock;
end;

{ TWindowBox }

procedure TWindowBox.Paint;
var
  R: TRectangle;
  MousePos: TVector2;
  TitleRect: TRectangle;
begin
  MousePos := GetMousePosition;

  if FDraggable and FDragging then
  begin
    if IsMouseButtonDown(MOUSE_LEFT_BUTTON) then
    begin
      RelativeLeft := Round(MousePos.x - FDragOffset.x);
      RelativeTop := Round(MousePos.y - FDragOffset.y);
      Left := RelativeLeft;
      Top := RelativeTop;
    end
    else
      FDragging := False;
  end;

  R := RectangleCreate(Left, Top, Width, Height);

  if FDraggable then
  begin
    TitleRect := RectangleCreate(Left, Top, Width, RAYGUI_WINDOWBOX_STATUSBAR_HEIGHT);
    if IsMouseButtonPressed(MOUSE_LEFT_BUTTON) and CheckCollisionPointRec(MousePos, TitleRect) then
    begin
      FDragging := True;
      FDragOffset.x := MousePos.x - Left;
      FDragOffset.y := MousePos.y - Top;
    end;
  end;

  if GuiWindowBox(R, PAnsiChar(Caption)) = RESULT_PRESSED then
  begin
    if Assigned(FOnClose) then FOnClose(Self);
  end;
end;

constructor TWindowBox.Create(AParent: TControl);
begin
  inherited Create(AParent);
  Width := 400;
  Height := 300;
  FDraggable := True;
  FDragging := False;
end;

{ TPanel }

constructor TPanel.Create(AParent: TControl);
begin
  inherited Create(AParent);
  Width := 200;
  Height := 150;
  ClientMargins.SetMargins(4, 28, 4, 4);
end;

procedure TPanel.Paint;
var
  R: TRectangle;
begin
  R := RectangleCreate(Left, Top, Width, Height);
  GuiPanel(R, PAnsiChar(Caption));
end;

{ TLabel }

constructor TLabel.Create(AParent: TControl);
begin
  inherited Create(AParent);
  Width := 200;
  Height := 20;
end;

procedure TLabel.Paint;
var
  R: TRectangle;
begin
  R := RectangleCreate(Left, Top, Width, Height);
  GuiLabel(R, PAnsiChar(Caption));
end;

{ TButton }

constructor TButton.Create(AParent: TControl);
begin
  inherited Create(AParent);
  Width := 100;
  Height := 24;
end;

procedure TButton.Paint;
var
  R: TRectangle;
begin
  R := RectangleCreate(Left, Top, Width, Height);
  if GuiButton(R, PAnsiChar(Caption)) = RESULT_PRESSED then
  begin
    if Assigned(FOnButtonClick) then FOnButtonClick(Self);
  end;
end;

{ TLabelButton }

constructor TLabelButton.Create(AParent: TControl);
begin
  inherited Create(AParent);
  Width := 100;
  Height := 24;
end;

procedure TLabelButton.Paint;
var
  R: TRectangle;
begin
  R := RectangleCreate(Left, Top, Width, Height);
  if GuiLabelButton(R, PAnsiChar(Caption)) = RESULT_PRESSED then
  begin
    if Assigned(FOnButtonClick) then FOnButtonClick(Self);
  end;
end;

{ TToggle }

constructor TToggle.Create(AParent: TControl);
begin
  inherited Create(AParent);
  Width := 80;
  Height := 24;
end;

procedure TToggle.Paint;
var
  R: TRectangle;
begin
  R := RectangleCreate(Left, Top, Width, Height);
  if GuiToggle(R, PAnsiChar(Caption), @FToggle) = RESULT_CHANGED then
  begin
    if Assigned(FOnToggleClick) then FOnToggleClick(Self, FToggle);
  end;
end;

{ TToggleGroup }

constructor TToggleGroup.Create(AParent: TControl);
begin
  inherited Create(AParent);
  Width := 200;
  Height := 24;
end;

procedure TToggleGroup.Paint;
var
  R: TRectangle;
begin
  R := RectangleCreate(Left, Top, Width, Height);
  if GuiToggleGroup(R, PAnsiChar(Caption), @FActiveToggle) = RESULT_CHANGED then
  begin
    if Assigned(FOnToggleClick) then FOnToggleClick(Self, FActiveToggle);
  end;
end;

{ TCheckBox }

constructor TCheckBox.Create(AParent: TControl);
begin
  inherited Create(AParent);
  Width := 80;
  Height := 20;
  FChecked := False;
end;

procedure TCheckBox.Paint;
var
  R: TRectangle;
begin
  R := RectangleCreate(Left, Top, Width, Height);
  if GuiCheckBox(R, PAnsiChar(Caption), @FChecked) = RESULT_CHANGED then
  begin
    if Assigned(FOnChecked) then FOnChecked(Self, FChecked);
  end;
end;

{ TComboBox }

constructor TComboBox.Create(AParent: TControl);
begin
  inherited Create(AParent);
  Width := 120;
  Height := 24;
  FActive := 0;
end;

procedure TComboBox.Paint;
var
  R: TRectangle;
begin
  R := RectangleCreate(Left, Top, Width, Height);
  if GuiComboBox(R, PAnsiChar(Caption), @FActive) = RESULT_CHANGED then
  begin
    if Assigned(FOnChange) then FOnChange(Self, FActive);
  end;
end;

{ TDropdownBox }

constructor TDropdownBox.Create(AParent: TControl);
begin
  inherited Create(AParent);
  Width := 120;
  Height := 24;
  FActive := 0;
  FEditMode := False;
end;

procedure TDropdownBox.Paint;
var
  R: TRectangle;
begin
  R := RectangleCreate(Left, Top, Width, Height);
  if GuiDropdownBox(R, PAnsiChar(Caption), @FActive, FEditMode) = RESULT_PRESSED then
  begin
    FEditMode := not FEditMode;
    if not FEditMode then
      if Assigned(FOnChange) then FOnChange(Self, FActive);
  end;
end;

{ TSpinner }

constructor TSpinner.Create(AParent: TControl);
begin
  inherited Create(AParent);
  Width := 120;
  Height := 24;
  FMinValue := 0;
  FMaxValue := 100;
  FValue := 0;
  FEditMode := False;
end;

procedure TSpinner.Paint;
var
  R, ValueBoxR: TRectangle;
  OldValue: Integer;
  MousePos: TVector2;
  ButtonW, Spacing: Integer;
begin
  R := RectangleCreate(Left, Top, Width, Height);
  OldValue := FValue;

  ButtonW := GuiGetStyle(VALUEBOX, SPINNER_BUTTON_WIDTH);
  Spacing := GuiGetStyle(VALUEBOX, SPINNER_BUTTON_SPACING);

  ValueBoxR := RectangleCreate(
    Left + ButtonW + Spacing,
    Top,
    Width - 2 * (ButtonW + Spacing),
    Height
  );

  MousePos := GetMousePosition;

  if FEditMode then
  begin
    if (IsMouseButtonPressed(MOUSE_BUTTON_LEFT) and
        not CheckCollisionPointRec(MousePos, ValueBoxR)) or
       IsKeyPressed(KEY_ENTER) or IsKeyPressed(KEY_ESCAPE) then
      FEditMode := False;
  end
  else
  begin
    if IsMouseButtonPressed(MOUSE_BUTTON_LEFT) and
       CheckCollisionPointRec(MousePos, ValueBoxR) then
      FEditMode := True;
  end;

  GuiSpinner(R, PAnsiChar(Caption), @FValue, FMinValue, FMaxValue, FEditMode);
  if FValue <> OldValue then
  begin
    if Assigned(FOnChange) then FOnChange(Self, FValue);
  end;
end;

{ TValueBox }

constructor TValueBox.Create(AParent: TControl);
begin
  inherited Create(AParent);
  Width := 80;
  Height := 24;
  FMinValue := 0;
  FMaxValue := 100;
  FValue := 0;
  FEditMode := False;
end;

procedure TValueBox.Paint;
var
  R: TRectangle;
  OldValue: Integer;
begin
  R := RectangleCreate(Left, Top, Width, Height);
  OldValue := FValue;
  GuiValueBox(R, PAnsiChar(Caption), @FValue, FMinValue, FMaxValue, FEditMode);
  if FValue <> OldValue then
  begin
    if Assigned(FOnChange) then FOnChange(Self, FValue);
  end;
end;

{ TTextBox }
constructor TTextBox.Create(AParent: TControl);
begin
  inherited Create(AParent);
  Width := 120;
  Height := 24;
  FTextSize := 512;
  FEditMode := False;
  FillChar(FText, SizeOf(FText), 0);
end;

function TTextBox.GetText: PAnsiChar;
begin
  Result := @FText[0];
end;

function TTextBox.GetEditMode: Boolean;
begin
  Result := FEditMode;
end;

procedure TTextBox.SetEditMode(AValue: Boolean);
begin
  FEditMode := AValue;
end;

procedure TTextBox.Paint;
var
  R: TRectangle;
  MousePos: TVector2;
  OldText: string;
begin
  R := RectangleCreate(Left, Top, Width, Height);
  MousePos := GetMousePosition;

  // Управление фокусом по клику мыши
  if IsMouseButtonPressed(MOUSE_LEFT_BUTTON) then
  begin
    if CheckCollisionPointRec(MousePos, R) then
      FEditMode := True
    else
      FEditMode := False;
  end;

  // Сохраняем старый текст
  OldText := StrPas(@FText[0]);

  // GuiTextBox — FEditMode передаётся по ссылке (var в raygui.pas)
  GuiTextBox(R, @FText[0], FTextSize, FEditMode);

  // Вызываем OnChange при любом изменении текста (real-time)
  if FEditMode and (StrPas(@FText[0]) <> OldText) then
  begin
    if Assigned(FOnChange) then FOnChange(Self);
  end;
end;

{ TSlider }

constructor TSlider.Create(AParent: TControl);
begin
  inherited Create(AParent);
  Width := 200;
  Height := 20;
  FMinValue := 0;
  FMaxValue := 1;
  FValue := 0;
end;

procedure TSlider.Paint;
var
  R: TRectangle;
begin
  R := RectangleCreate(Left, Top, Width, Height);
  if GuiSlider(R, PAnsiChar(Caption), PAnsiChar(CaptionRight), @FValue, FMinValue, FMaxValue) = RESULT_CHANGED then
  begin
    CaptionRight := FormatFloat('0.##',FValue);
    if Assigned(FOnSliderChange) then FOnSliderChange(Self, FValue);
  end;
end;

{ TSliderBar }

constructor TSliderBar.Create(AParent: TControl);
begin
  inherited Create(AParent);
  Width := 200;
  Height := 20;
  FMinValue := 0;
  FMaxValue := 1;
  FValue := 0;
end;

procedure TSliderBar.Paint;
var
  R: TRectangle;

begin
  R := RectangleCreate(Left, Top, Width, Height);
  if GuiSliderBar(R, PAnsiChar(Caption), PAnsiChar(CaptionRight), @FValue, FMinValue, FMaxValue) = RESULT_CHANGED then
  begin
    CaptionRight := FormatFloat('0.##',FValue);;
    if Assigned(FOnSliderChange) then FOnSliderChange(Self, FValue);
  end;
end;

{ TProgressBar }

constructor TProgressBar.Create(AParent: TControl);
begin
  inherited Create(AParent);
  Width := 200;
  Height := 20;
  FMinValue := 0;
  FMaxValue := 1;
  FValue := 0;
end;

procedure TProgressBar.Paint;
var
  R: TRectangle;
begin
  R := RectangleCreate(Left, Top, Width, Height);
  GuiProgressBar(R, PAnsiChar(Caption), PAnsiChar(CaptionRight), @FValue, FMinValue, FMaxValue);
end;

{ TStatusBar }

constructor TStatusBar.Create(AParent: TControl);
begin
  inherited Create(AParent);
  Width := 200;
  Height := 24;
end;

procedure TStatusBar.Paint;
var
  R: TRectangle;
begin
  R := RectangleCreate(Left, Top, Width, Height);
  GuiStatusBar(R, PAnsiChar(Caption));
end;

{ TDummyRec }

constructor TDummyRec.Create(AParent: TControl);
begin
  inherited Create(AParent);
  Width := 200;
  Height := 24;
end;

procedure TDummyRec.Paint;
var
  R: TRectangle;
begin
  R := RectangleCreate(Left, Top, Width, Height);
  GuiDummyRec(R, PAnsiChar(Caption));
end;

{ TLine }

constructor TLine.Create(AParent: TControl);
begin
  inherited Create(AParent);
  Width := 200;
  Height := 18;
end;

procedure TLine.Paint;
var
  R: TRectangle;
begin
  R := RectangleCreate(Left, Top, Width, Height);
  GuiLine(R, PAnsiChar(Caption));
end;

{ TListView }

constructor TListView.Create(AParent: TControl);
begin
  inherited Create(AParent);
  Width := 200;
  Height := 200;
  FActive := -1;
  FScrollIndex := 0;
end;

procedure TListView.Paint;
var
  R: TRectangle;
  prevActive: Integer;
begin
  R := RectangleCreate(Left, Top, Width, Height);
  prevActive := FActive;
  if GuiListView(R, PAnsiChar(Caption), @FScrollIndex, @FActive) = RESULT_CHANGED then
  begin
    if (FActive <> prevActive) and Assigned(FOnChange) then
      FOnChange(Self, FActive);
  end;
end;

{ TTabBar }

constructor TTabBar.Create(AParent: TControl);
begin
  inherited Create(AParent);
  Width := 400;
  Height := 24;
  FActive := 0;
  FCount := 0;
  // GuiSetStyle(TABBAR, TAB_ITEMS_WIDTH, 120)
  // GuiSetStyle(DEFAULT, TEXT_ALIGNMENT, TextAlignment);
end;

function TTabBar.GetTabWidth: Integer;
begin
  result := GuiGetStyle(TABBAR, TAB_ITEMS_WIDTH);
end;

procedure TTabBar.SetTabWidth(AValue: Integer);
begin
  GuiSetStyle(TABBAR, TAB_ITEMS_WIDTH, AValue)
end;

procedure TTabBar.Paint;
var
  R: TRectangle;
  hscroll: Integer;
begin
  R := RectangleCreate(Left, Top, Width, Height);
  hscroll := 0;
  if GuiTabBar(R, PAnsiChar(Caption), @hscroll, @FActive) = RESULT_CHANGED then
  begin
    if Assigned(FOnChange) then FOnChange(Self, FActive);
  end;
end;

{ TScrollPanel }

constructor TScrollPanel.Create(AParent: TControl);
begin
  inherited Create(AParent);
  Width := 300;
  Height := 200;
  FScroll := Vector2Create(0, 0);
end;

procedure TScrollPanel.Paint;
var
  R: TRectangle;
  content: TRectangle;
begin
  R := RectangleCreate(Left, Top, Width, Height);
  content := RectangleCreate(Left, Top, Width, Height * 2);
  GuiScrollPanel(R, PAnsiChar(Caption), content, @FScroll, @FView);
end;

{ TGrid }

constructor TGrid.Create(AParent: TControl);
begin
  inherited Create(AParent);
  Width := 200;
  Height := 200;
  FSpacing := 64;
  FSubdivs := 4;
end;

procedure TGrid.Paint;
var
  R: TRectangle;
begin
  R := RectangleCreate(Left, Top, Width, Height);
  GuiGrid(R, PAnsiChar(Caption), FSpacing, FSubdivs, @FMouseCell);
end;

end.
