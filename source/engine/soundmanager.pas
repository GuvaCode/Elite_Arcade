unit SoundManager;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, raylib, Generics.Collections, SyncObjs, Math;

type
  TSoundHandle = Integer;
  TMusicHandle = Integer;

  // Информация о звуке
  TSoundInfo = record
    Sound: TSound;           // Оригинальный звук или псевдоним (raylib)
    FileName: string;        // Путь к файлу
    RefCount: Integer;       // Счетчик ссылок
    Loaded: Boolean;         // Флаг загрузки
    IsAlias: Boolean;        // Является ли псевдонимом
    ParentHandle: TSoundHandle; // Для псевдонимов: handle оригинального звука
  end;

  // Информация о музыке
  TMusicInfo = record
    Music: TMusic;           // Музыкальный поток (raylib)
    FileName: string;        // Путь к файлу
    RefCount: Integer;       // Счетчик ссылок
    Loaded: Boolean;         // Флаг загрузки
    Looping: Boolean;        // Зацикливание
    Volume: Single;          // Громкость (0.0 - 1.0)
  end;

  // Ссылка на звук (безопасный дескриптор)
  TSoundRef = record
    Handle: TSoundHandle;
  end;

  // Ссылка на музыку (безопасный дескриптор)
  TMusicRef = record
    Handle: TMusicHandle;
  end;

  { TSoundManager - Безопасный менеджер звуков и музыки }
  TSoundManager = class
  private
    FSounds: specialize TDictionary<TSoundHandle, TSoundInfo>;
    FMusics: specialize TDictionary<TMusicHandle, TMusicInfo>;
    FNextSoundHandle: TSoundHandle;
    FNextMusicHandle: TMusicHandle;
    FCriticalSection: TCriticalSection;
    FDefaultVolume: Single;
    FDefaultMusicVolume: Single;

    function GetNewSoundHandle: TSoundHandle;
    function GetNewMusicHandle: TMusicHandle;
    function InternalLoadSound(const FilePath: string): TSoundHandle;
    function InternalLoadMusic(const FilePath: string): TMusicHandle;
    function GetSoundInfoByHandle(Handle: TSoundHandle): TSoundInfo;
  public
    constructor Create;
    destructor Destroy; override;

    // ----- Звуки (Sound) -----

    // Загрузить звук из файла
    function LoadSound(const FilePath: string): TSoundRef;

    // Создать псевдоним для существующего звука (использует LoadSoundAlias)
    function CreateAlias(const SourceSound: TSoundRef): TSoundRef;

    // Освободить звук
    procedure UnloadSound(var SoundRef: TSoundRef);

    // Воспроизвести звук
    procedure PlaySound(const SoundRef: TSoundRef; Volume: Single = 1.0);

    // Остановить звук
    procedure StopSound(const SoundRef: TSoundRef);

    // Проверить, играет ли звук
    function IsSoundPlaying(const SoundRef: TSoundRef): Boolean;

    // Установить громкость для конкретного звука
    procedure SetSoundVolume(const SoundRef: TSoundRef; Volume: Single);

    // Установить глобальную громкость
    procedure SetMasterVolume(Volume: Single);

    // Получить глобальную громкость
    function GetMasterVolume: Single;

    // ----- Музыка (Music) -----

    // Загрузить музыку из файла
    function LoadMusic(const FilePath: string; Looping: Boolean = True): TMusicRef;

    // Освободить музыку
    procedure UnloadMusic(var MusicRef: TMusicRef);

    // Воспроизвести музыку
    procedure PlayMusic(const MusicRef: TMusicRef);

    // Остановить музыку
    procedure StopMusic(const MusicRef: TMusicRef);

    // Обновить музыкальный поток
    procedure UpdateMusic(const MusicRef: TMusicRef);

    // Проверить, играет ли музыка
    function IsMusicPlaying(const MusicRef: TMusicRef): Boolean;

    // Установить громкость для конкретной музыки
    procedure SetMusicVolume(const MusicRef: TMusicRef; Volume: Single);

    // Установить глобальную громкость для музыки
    procedure SetMasterMusicVolume(Volume: Single);

    // Установить зацикливание для музыки
    procedure SetMusicLooping(const MusicRef: TMusicRef; Looping: Boolean);

    // Получить длительность музыки
    function GetMusicTimeLength(const MusicRef: TMusicRef): Single;

    // Получить текущую позицию
    function GetMusicTimePlayed(const MusicRef: TMusicRef): Single;

    // ----- Общие методы -----

    // Очистить неиспользуемые ресурсы
    procedure CleanupUnused;

    // Вывести статистику
    procedure PrintStats;

    // Выгрузить все ресурсы
    procedure UnloadAll;
  end;

implementation

constructor TSoundManager.Create;
begin
  inherited Create;
  FSounds := specialize TDictionary<TSoundHandle, TSoundInfo>.Create;
  FMusics := specialize TDictionary<TMusicHandle, TMusicInfo>.Create;
  FNextSoundHandle := 1;
  FNextMusicHandle := 1;
  FCriticalSection := TCriticalSection.Create;
  FDefaultVolume := 1.0;
  FDefaultMusicVolume := 1.0;

  if not raylib.IsAudioDeviceReady() then
    raylib.InitAudioDevice();
end;

destructor TSoundManager.Destroy;
begin
  UnloadAll;
  FCriticalSection.Free;

  if raylib.IsAudioDeviceReady() then
    raylib.CloseAudioDevice();

  inherited Destroy;
end;

function TSoundManager.GetNewSoundHandle: TSoundHandle;
begin
  Result := FNextSoundHandle;
  Inc(FNextSoundHandle);
end;

function TSoundManager.GetNewMusicHandle: TMusicHandle;
begin
  Result := FNextMusicHandle;
  Inc(FNextMusicHandle);
end;

function TSoundManager.GetSoundInfoByHandle(Handle: TSoundHandle): TSoundInfo;
begin
  if not FSounds.TryGetValue(Handle, Result) then
    FillChar(Result, SizeOf(TSoundInfo), 0);
end;

function TSoundManager.InternalLoadSound(const FilePath: string): TSoundHandle;
var
  Info: TSoundInfo;
begin
  Result := GetNewSoundHandle;
  FillChar(Info, SizeOf(TSoundInfo), 0);

  Info.Sound := raylib.LoadSound(PAnsiChar(FilePath));

  if Info.Sound.frameCount > 0 then
  begin
    Info.FileName := FilePath;
    Info.Loaded := True;
    Info.RefCount := 1;
    Info.IsAlias := False;
    Info.ParentHandle := -1;

    FSounds.Add(Result, Info);
  end
  else
    Result := -1;
end;

function TSoundManager.InternalLoadMusic(const FilePath: string): TMusicHandle;
var
  Info: TMusicInfo;
begin
  Result := GetNewMusicHandle;
  FillChar(Info, SizeOf(TMusicInfo), 0);

  Info.Music := raylib.LoadMusicStream(PAnsiChar(FilePath));

  if Info.Music.ctxData <> nil then
  begin
    Info.FileName := FilePath;
    Info.Loaded := True;
    Info.RefCount := 1;
    Info.Looping := True;
    Info.Volume := FDefaultMusicVolume;

    raylib.SetMusicVolume(Info.Music, Info.Volume);
    FMusics.Add(Result, Info);
  end
  else
    Result := -1;
end;

function TSoundManager.LoadSound(const FilePath: string): TSoundRef;
var
  Handle: TSoundHandle;
  Info: TSoundInfo;
  Found: Boolean;
begin
  Result.Handle := -1;

  FCriticalSection.Enter;
  try
    Found := False;

    // Поиск существующего звука с таким же файлом
    for Handle in FSounds.Keys do
    begin
      Info := FSounds[Handle];
      if Info.Loaded and not Info.IsAlias and (Info.FileName = FilePath) then
      begin
        Found := True;
        Break;
      end;
    end;

    // Если звук не найден, загружаем новый
    if not Found then
    begin
      Handle := InternalLoadSound(FilePath);
      if Handle < 0 then
        Exit;
    end;

    // Увеличиваем счетчик ссылок
    Info := FSounds[Handle];
    Inc(Info.RefCount);
    FSounds[Handle] := Info;
    Result.Handle := Handle;

  finally
    FCriticalSection.Leave;
  end;
end;

function TSoundManager.CreateAlias(const SourceSound: TSoundRef): TSoundRef;
var
  Handle: TSoundHandle;
  SourceInfo: TSoundInfo;
  AliasInfo: TSoundInfo;
  AliasSound: TSound;
begin
  Result.Handle := -1;

  if SourceSound.Handle < 0 then
    Exit;

  FCriticalSection.Enter;
  try
    if FSounds.TryGetValue(SourceSound.Handle, SourceInfo) and SourceInfo.Loaded then
    begin
      // Используем встроенную функцию Raylib для создания псевдонима
      // Но только если исходный звук не является псевдонимом
      if not SourceInfo.IsAlias then
        AliasSound := raylib.LoadSoundAlias(SourceInfo.Sound)
      else
      begin
        // Если исходный звук уже псевдоним, получаем оригинальный звук
        if FSounds.TryGetValue(SourceInfo.ParentHandle, SourceInfo) then
          AliasSound := raylib.LoadSoundAlias(SourceInfo.Sound)
        else
          Exit;
      end;

      Handle := GetNewSoundHandle;
      FillChar(AliasInfo, SizeOf(TSoundInfo), 0);

      AliasInfo.Sound := AliasSound;
      AliasInfo.FileName := SourceInfo.FileName;
      AliasInfo.Loaded := True;
      AliasInfo.RefCount := 1;
      AliasInfo.IsAlias := True;
      AliasInfo.ParentHandle := SourceSound.Handle;

      FSounds.Add(Handle, AliasInfo);
      Result.Handle := Handle;
    end;
  finally
    FCriticalSection.Leave;
  end;
end;

procedure TSoundManager.UnloadSound(var SoundRef: TSoundRef);
var
  Info: TSoundInfo;
  ParentInfo: TSoundInfo;
begin
  if SoundRef.Handle < 0 then
    Exit;

  FCriticalSection.Enter;
  try
    if FSounds.TryGetValue(SoundRef.Handle, Info) then
    begin
      Dec(Info.RefCount);

      if Info.RefCount <= 0 then
      begin
        if Info.Loaded then
        begin
          // Используем правильную функцию выгрузки
          if Info.IsAlias then
            raylib.UnloadSoundAlias(Info.Sound)  // Для псевдонимов
          else
            raylib.UnloadSound(Info.Sound);      // Для оригинальных звуков

          Info.Loaded := False;
        end;

        // Если это псевдоним, уменьшаем счетчик ссылок родительского звука
        if Info.IsAlias and (Info.ParentHandle >= 0) then
        begin
          if FSounds.TryGetValue(Info.ParentHandle, ParentInfo) then
          begin
            Dec(ParentInfo.RefCount);
            FSounds[Info.ParentHandle] := ParentInfo;
          end;
        end;

        FSounds.Remove(SoundRef.Handle);
      end
      else
      begin
        FSounds[SoundRef.Handle] := Info;
      end;
    end;

    SoundRef.Handle := -1;
  finally
    FCriticalSection.Leave;
  end;
end;

procedure TSoundManager.PlaySound(const SoundRef: TSoundRef; Volume: Single);
var
  Info: TSoundInfo;
begin
  if SoundRef.Handle < 0 then
    Exit;

  FCriticalSection.Enter;
  try
    if FSounds.TryGetValue(SoundRef.Handle, Info) and Info.Loaded then
    begin
      raylib.SetSoundVolume(Info.Sound, Volume * FDefaultVolume);
      raylib.PlaySound(Info.Sound);
    end;
  finally
    FCriticalSection.Leave;
  end;
end;

procedure TSoundManager.StopSound(const SoundRef: TSoundRef);
var
  Info: TSoundInfo;
begin
  if SoundRef.Handle < 0 then
    Exit;

  FCriticalSection.Enter;
  try
    if FSounds.TryGetValue(SoundRef.Handle, Info) and Info.Loaded then
      raylib.StopSound(Info.Sound);
  finally
    FCriticalSection.Leave;
  end;
end;

function TSoundManager.IsSoundPlaying(const SoundRef: TSoundRef): Boolean;
var
  Info: TSoundInfo;
begin
  Result := False;

  if SoundRef.Handle < 0 then
    Exit;

  FCriticalSection.Enter;
  try
    if FSounds.TryGetValue(SoundRef.Handle, Info) and Info.Loaded then
      Result := raylib.IsSoundPlaying(Info.Sound);
  finally
    FCriticalSection.Leave;
  end;
end;

procedure TSoundManager.SetSoundVolume(const SoundRef: TSoundRef; Volume: Single);
var
  Info: TSoundInfo;
begin
  if SoundRef.Handle < 0 then
    Exit;

  FCriticalSection.Enter;
  try
    if FSounds.TryGetValue(SoundRef.Handle, Info) and Info.Loaded then
      raylib.SetSoundVolume(Info.Sound, Volume);
  finally
    FCriticalSection.Leave;
  end;
end;

procedure TSoundManager.SetMasterVolume(Volume: Single);
begin
  FCriticalSection.Enter;
  try
    FDefaultVolume := Max(0, Min(1, Volume));
  finally
    FCriticalSection.Leave;
  end;
end;

function TSoundManager.GetMasterVolume: Single;
begin
  FCriticalSection.Enter;
  try
    Result := FDefaultVolume;
  finally
    FCriticalSection.Leave;
  end;
end;

function TSoundManager.LoadMusic(const FilePath: string; Looping: Boolean): TMusicRef;
var
  Handle: TMusicHandle;
  Info: TMusicInfo;
  Found: Boolean;
begin
  Result.Handle := -1;

  FCriticalSection.Enter;
  try
    Found := False;

    for Handle in FMusics.Keys do
    begin
      Info := FMusics[Handle];
      if Info.Loaded and (Info.FileName = FilePath) then
      begin
        Found := True;
        Break;
      end;
    end;

    if not Found then
    begin
      Handle := InternalLoadMusic(FilePath);
      if Handle < 0 then
        Exit;
    end;

    Info := FMusics[Handle];
    Inc(Info.RefCount);
    Info.Looping := Looping;
    Info.Volume := FDefaultMusicVolume;

    // Устанавливаем зацикливание напрямую в структуре TMusic
    Info.Music.looping := Looping;

    raylib.SetMusicVolume(Info.Music, Info.Volume);
    FMusics[Handle] := Info;

    Result.Handle := Handle;

  finally
    FCriticalSection.Leave;
  end;
end;

procedure TSoundManager.UnloadMusic(var MusicRef: TMusicRef);
var
  Info: TMusicInfo;
begin
  if MusicRef.Handle < 0 then
    Exit;

  FCriticalSection.Enter;
  try
    if FMusics.TryGetValue(MusicRef.Handle, Info) then
    begin
      Dec(Info.RefCount);

      if Info.RefCount <= 0 then
      begin
        if Info.Loaded then
        begin
          if raylib.IsMusicStreamPlaying(Info.Music) then
            raylib.StopMusicStream(Info.Music);
          raylib.UnloadMusicStream(Info.Music);
          Info.Loaded := False;
        end;
        FMusics.Remove(MusicRef.Handle);
      end
      else
      begin
        FMusics[MusicRef.Handle] := Info;
      end;
    end;

    MusicRef.Handle := -1;
  finally
    FCriticalSection.Leave;
  end;
end;

procedure TSoundManager.PlayMusic(const MusicRef: TMusicRef);
var
  Info: TMusicInfo;
begin
  if MusicRef.Handle < 0 then
    Exit;

  FCriticalSection.Enter;
  try
    if FMusics.TryGetValue(MusicRef.Handle, Info) and Info.Loaded then
    begin
      // Убеждаемся, что зацикливание установлено правильно
      Info.Music.looping := Info.Looping;
      FMusics[MusicRef.Handle] := Info;
      raylib.PlayMusicStream(Info.Music);
    end;
  finally
    FCriticalSection.Leave;
  end;
end;

procedure TSoundManager.StopMusic(const MusicRef: TMusicRef);
var
  Info: TMusicInfo;
begin
  if MusicRef.Handle < 0 then
    Exit;

  FCriticalSection.Enter;
  try
    if FMusics.TryGetValue(MusicRef.Handle, Info) and Info.Loaded then
    begin
      if raylib.IsMusicStreamPlaying(Info.Music) then
        raylib.StopMusicStream(Info.Music);
    end;
  finally
    FCriticalSection.Leave;
  end;
end;

procedure TSoundManager.UpdateMusic(const MusicRef: TMusicRef);
var
  Info: TMusicInfo;
begin
  if MusicRef.Handle < 0 then
    Exit;

  FCriticalSection.Enter;
  try
    if FMusics.TryGetValue(MusicRef.Handle, Info) and Info.Loaded then
    begin
      if raylib.IsMusicStreamPlaying(Info.Music) then
        raylib.UpdateMusicStream(Info.Music);
    end;
  finally
    FCriticalSection.Leave;
  end;
end;

function TSoundManager.IsMusicPlaying(const MusicRef: TMusicRef): Boolean;
var
  Info: TMusicInfo;
begin
  Result := False;

  if MusicRef.Handle < 0 then
    Exit;

  FCriticalSection.Enter;
  try
    if FMusics.TryGetValue(MusicRef.Handle, Info) and Info.Loaded then
      Result := raylib.IsMusicStreamPlaying(Info.Music);
  finally
    FCriticalSection.Leave;
  end;
end;

procedure TSoundManager.SetMusicVolume(const MusicRef: TMusicRef; Volume: Single);
var
  Info: TMusicInfo;
begin
  if MusicRef.Handle < 0 then
    Exit;

  FCriticalSection.Enter;
  try
    if FMusics.TryGetValue(MusicRef.Handle, Info) and Info.Loaded then
    begin
      Info.Volume := Volume;
      raylib.SetMusicVolume(Info.Music, Volume * FDefaultMusicVolume);
      FMusics[MusicRef.Handle] := Info;
    end;
  finally
    FCriticalSection.Leave;
  end;
end;

procedure TSoundManager.SetMasterMusicVolume(Volume: Single);
var
  Handle: TMusicHandle;
  Info: TMusicInfo;
begin
  FCriticalSection.Enter;
  try
    FDefaultMusicVolume := Max(0, Min(1, Volume));

    for Handle in FMusics.Keys do
    begin
      Info := FMusics[Handle];
      raylib.SetMusicVolume(Info.Music, Info.Volume * FDefaultMusicVolume);
    end;
  finally
    FCriticalSection.Leave;
  end;
end;

procedure TSoundManager.SetMusicLooping(const MusicRef: TMusicRef; Looping: Boolean);
var
  Info: TMusicInfo;
begin
  if MusicRef.Handle < 0 then
    Exit;

  FCriticalSection.Enter;
  try
    if FMusics.TryGetValue(MusicRef.Handle, Info) and Info.Loaded then
    begin
      Info.Looping := Looping;
      // Устанавливаем зацикливание напрямую в структуре TMusic
      Info.Music.looping := Looping;
      FMusics[MusicRef.Handle] := Info;
    end;
  finally
    FCriticalSection.Leave;
  end;
end;

function TSoundManager.GetMusicTimeLength(const MusicRef: TMusicRef): Single;
var
  Info: TMusicInfo;
begin
  Result := 0;

  if MusicRef.Handle < 0 then
    Exit;

  FCriticalSection.Enter;
  try
    if FMusics.TryGetValue(MusicRef.Handle, Info) and Info.Loaded then
      Result := raylib.GetMusicTimeLength(Info.Music);
  finally
    FCriticalSection.Leave;
  end;
end;

function TSoundManager.GetMusicTimePlayed(const MusicRef: TMusicRef): Single;
var
  Info: TMusicInfo;
begin
  Result := 0;

  if MusicRef.Handle < 0 then
    Exit;

  FCriticalSection.Enter;
  try
    if FMusics.TryGetValue(MusicRef.Handle, Info) and Info.Loaded then
      Result := raylib.GetMusicTimePlayed(Info.Music);
  finally
    FCriticalSection.Leave;
  end;
end;

procedure TSoundManager.CleanupUnused;
var
  Handle: TSoundHandle;
  Info: TSoundInfo;
  MusicHandle: TMusicHandle;
  MusicInfo: TMusicInfo;
  ToRemoveSounds: specialize TList<TSoundHandle>;
  ToRemoveMusic: specialize TList<TMusicHandle>;
begin
  ToRemoveSounds := specialize TList<TSoundHandle>.Create;
  ToRemoveMusic := specialize TList<TMusicHandle>.Create;

  try
    FCriticalSection.Enter;
    try
      // Находим неиспользуемые звуки
      for Handle in FSounds.Keys do
      begin
        Info := FSounds[Handle];
        if (Info.RefCount <= 0) and Info.Loaded then
        begin
          if Info.IsAlias then
            raylib.UnloadSoundAlias(Info.Sound)
          else
            raylib.UnloadSound(Info.Sound);
          Info.Loaded := False;
          ToRemoveSounds.Add(Handle);
        end;
      end;

      for Handle in ToRemoveSounds do
        FSounds.Remove(Handle);

      // Находим неиспользуемую музыку
      for MusicHandle in FMusics.Keys do
      begin
        MusicInfo := FMusics[MusicHandle];
        if (MusicInfo.RefCount <= 0) and MusicInfo.Loaded then
        begin
          if raylib.IsMusicStreamPlaying(MusicInfo.Music) then
            raylib.StopMusicStream(MusicInfo.Music);
          raylib.UnloadMusicStream(MusicInfo.Music);
          MusicInfo.Loaded := False;
          ToRemoveMusic.Add(MusicHandle);
        end;
      end;

      for MusicHandle in ToRemoveMusic do
        FMusics.Remove(MusicHandle);

    finally
      FCriticalSection.Leave;
    end;
  finally
    ToRemoveSounds.Free;
    ToRemoveMusic.Free;
  end;
end;

procedure TSoundManager.PrintStats;
var
  Info: TSoundInfo;
  MusicInfo: TMusicInfo;
  SoundCount, AliasCount, LoadedMusicCount, TotalRefs: Integer;
begin
  SoundCount := 0;
  AliasCount := 0;
  LoadedMusicCount := 0;
  TotalRefs := 0;

  FCriticalSection.Enter;
  try
    for Info in FSounds.Values do
    begin
      if Info.Loaded then
      begin
        if Info.IsAlias then
          Inc(AliasCount)
        else
          Inc(SoundCount);
      end;
      Inc(TotalRefs, Info.RefCount);
    end;

    for MusicInfo in FMusics.Values do
      if MusicInfo.Loaded then
        Inc(LoadedMusicCount);

  finally
    FCriticalSection.Leave;
  end;

  // // Writeln('=== Статистика менеджера звуков ===');
  // // Writeln(Format('Оригинальных звуков: %d', [SoundCount]));
  // // Writeln(Format('Псевдонимов звуков: %d', [AliasCount]));
  // // Writeln(Format('Музыкальных потоков: %d', [LoadedMusicCount]));
  // // Writeln(Format('Всего активных ссылок: %d', [TotalRefs]));
  // // Writeln(Format('Громкость звуков: %.2f', [FDefaultVolume]));
  // // Writeln(Format('Громкость музыки: %.2f', [FDefaultMusicVolume]));
end;

procedure TSoundManager.UnloadAll;
var
  Info: TSoundInfo;
  MusicInfo: TMusicInfo;
begin
  FCriticalSection.Enter;
  try
    // Выгружаем все звуки
    for Info in FSounds.Values do
    begin
      if Info.Loaded then
      begin
        if Info.IsAlias then
          raylib.UnloadSoundAlias(Info.Sound)
        else
          raylib.UnloadSound(Info.Sound);
      end;
    end;
    FSounds.Clear;

    // Выгружаем всю музыку
    for MusicInfo in FMusics.Values do
    begin
      if MusicInfo.Loaded then
      begin
        if raylib.IsMusicStreamPlaying(MusicInfo.Music) then
          raylib.StopMusicStream(MusicInfo.Music);
        raylib.UnloadMusicStream(MusicInfo.Music);
      end;
    end;
    FMusics.Clear;

    FNextSoundHandle := 1;
    FNextMusicHandle := 1;

  finally
    FCriticalSection.Leave;
  end;
end;

end.
