unit uHyperjump;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, raylib, raymath, r3d;

type
  THyperjumpPhase = (hjpIdle, hjpEntry, hjpExit);

  THyperjumpEffect = class
  private
    FEntryShader: PR3D_ScreenShader;
    FExitShader: PR3D_ScreenShader;
    FPhase: THyperjumpPhase;
    FAlpha: Single;
    FStartTime: Double;
    FDuration: Single;
  public
    constructor Create;
    destructor Destroy; override;
    procedure StartEntry;
    procedure StartExit;
    procedure Stop;
    procedure Update(DeltaTime: Single);
    procedure Apply;
    property Phase: THyperjumpPhase read FPhase;
  end;

implementation

constructor THyperjumpEffect.Create;
begin
  inherited Create;
  FPhase := hjpIdle;
  FAlpha := 0.0;
  FDuration := 2.0;
  FEntryShader := nil;
  FExitShader := nil;
end;

destructor THyperjumpEffect.Destroy;
begin
  Stop;
  if FEntryShader <> nil then
  begin
    R3D_UnloadScreenShader(FEntryShader);
    FEntryShader := nil;
  end;
  if FExitShader <> nil then
  begin
    R3D_UnloadScreenShader(FExitShader);
    FExitShader := nil;
  end;
  inherited Destroy;
end;

procedure THyperjumpEffect.StartEntry;
begin
  Stop;
  if FEntryShader = nil then
    FEntryShader := R3D_LoadScreenShader(PAnsiChar('data/shaders/hyperspace_entry.glsl'));
  if FEntryShader = nil then Exit;

  FPhase := hjpEntry;
  FAlpha := 0.0;
  FStartTime := GetTime;
  R3D_SetScreenShaderChain(R3D_SCREEN_SHADER_STAGE_OUTPUT, @FEntryShader, 1);
end;

procedure THyperjumpEffect.StartExit;
begin
  Stop;
  if FExitShader = nil then
    FExitShader := R3D_LoadScreenShader(PAnsiChar('data/shaders/hyperspace_exit.glsl'));
  if FExitShader = nil then Exit;

  FPhase := hjpExit;
  FAlpha := 0.0;
  FStartTime := GetTime;
  R3D_SetScreenShaderChain(R3D_SCREEN_SHADER_STAGE_OUTPUT, @FExitShader, 1);
end;

procedure THyperjumpEffect.Stop;
begin
  FPhase := hjpIdle;
  FAlpha := 0.0;
  R3D_SetScreenShaderChain(R3D_SCREEN_SHADER_STAGE_OUTPUT, nil, 0);
end;

procedure THyperjumpEffect.Update(DeltaTime: Single);
var
  elapsed: Single;
begin
  if FPhase = hjpIdle then Exit;

  elapsed := GetTime - FStartTime;

  if elapsed < 0.3 then
    FAlpha := elapsed / 0.3
  else if elapsed > FDuration - 0.3 then
    FAlpha := (FDuration - elapsed) / 0.3
  else
    FAlpha := 1.0;

  FAlpha := Clamp(FAlpha, 0.0, 1.0);

  if elapsed >= FDuration then
    Stop;
end;

procedure THyperjumpEffect.Apply;
var
  time_val: Single;
  alpha_val: Single;
  Shader: PR3D_ScreenShader;
begin
  if FPhase = hjpIdle then Exit;
  if FAlpha <= 0.0 then Exit;

  if FPhase = hjpEntry then
    Shader := FEntryShader
  else
    Shader := FExitShader;

  if Shader = nil then Exit;

  time_val := GetTime - FStartTime;
  alpha_val := FAlpha;

  R3D_SetScreenShaderUniform(Shader, 'u_time', @time_val);
  R3D_SetScreenShaderUniform(Shader, 'u_alpha', @alpha_val);
end;

end.
