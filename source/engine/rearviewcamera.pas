unit RearViewCamera;

{$mode ObjFPC}{$H+}

interface

uses
  SysUtils, Math, raylib, rayMath, r3d, SpaceEngine;

type
  TRearViewCamera = class
  private
    FEngine: TSpaceEngine;
    FPlayer: TSpaceActor;
    FTarget: TRenderTexture2D;
    FSize: Integer;
    FInitialized: Boolean;
    FMargin: Integer;
    FFOV: Single;
    FDistance: Single;
    FRearCam: TSpaceCamera;
  public
    constructor Create(AEngine: TSpaceEngine);
    destructor Destroy; override;
    procedure Draw;
    procedure SetPlayer(AValue: TSpaceActor);
    property Size: Integer read FSize write FSize;
    property Margin: Integer read FMargin write FMargin;
  end;

implementation

constructor TRearViewCamera.Create(AEngine: TSpaceEngine);
begin
  inherited Create;
  FEngine := AEngine;
  FPlayer := nil;
  FSize := 180;
  FMargin := 20;
  FFOV := 60.0;
  FDistance := 5.0;
  FInitialized := False;
  FRearCam := TSpaceCamera.Create(True, FFOV);
end;

destructor TRearViewCamera.Destroy;
begin
  if FInitialized then
    UnloadRenderTexture(FTarget);
  FRearCam.Free;
  inherited Destroy;
end;

procedure TRearViewCamera.SetPlayer(AValue: TSpaceActor);
begin
  if FPlayer = AValue then Exit;
  FPlayer := AValue;
end;

procedure TRearViewCamera.Draw;
var
  camPos, camTarget, camUp: TVector3;
  srcRect, dstRect: TRectangle;
  x, y, sw, sh, i: Integer;
begin
  if (FPlayer = nil) or (FEngine = nil) then Exit;

  if not FInitialized then
  begin
    FTarget := LoadRenderTexture(FSize, FSize);
    FInitialized := True;
  end;

  camUp := Vector3Create(0, 1, 0);

  // Position camera behind the player
  camPos := Vector3Subtract(FPlayer.Position, Vector3Scale(FPlayer.GetForward(), FDistance));
  camPos := Vector3Add(camPos, Vector3Create(0, 0.5, 0));

  // Look forward from behind — see what's behind the ship
  camTarget := Vector3Add(FPlayer.Position, Vector3Scale(FPlayer.GetForward(), 50));

  FRearCam.Camera.position := camPos;
  FRearCam.Camera.target := camTarget;
  FRearCam.Camera.up := camUp;
  FRearCam.Camera.fovy := FFOV;
  FRearCam.Camera.projection := CAMERA_PERSPECTIVE;

  // Render scene to texture
  BeginTextureMode(FTarget);
    ClearBackground(BLACK);

    FRearCam.BeginDrawing;
      for i := 0 to FEngine.Count - 1 do
        TSpaceActor(FEngine.Items[i]).Render();
    FRearCam.EndDrawing;

  EndTextureMode;

  // Draw in top-right corner
  sw := GetScreenWidth;
  sh := GetScreenHeight;
  x := sw - FSize - FMargin;
  y := FMargin;

  srcRect := RectangleCreate(0, 0, FSize, -FSize);
  dstRect := RectangleCreate(x, y, FSize, FSize);

  DrawTexturePro(FTarget.texture, srcRect, dstRect,
    Vector2Create(0, 0), 0.0, WHITE);

  // Border
  DrawRectangleLines(x, y, FSize, FSize, GREEN);
  DrawText('REAR', x + 4, y + 2, 8, GREEN);
end;

end.
