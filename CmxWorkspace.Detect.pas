unit CmxWorkspace.Detect;

{ LOCAL FORK ONLY - a stand-in for the upstream unit of the same name.

  Since v1.12, upstream delphi-compiler compiles in W:\cmx-slots\lib\CmxWorkspace.Detect.pas,
  a unit from the author's private "cmx-slots" repository.
  That repository is not public (https://github.com/JavierusTk/cmx-slots returns 404),
  so upstream cannot be built as published on any other machine.

  This stand-in declares only the identifiers that the delphi-compiler units use,
  and its detection always answers "no cmx-workspace slot":
  - no project path has the shape of a slot (CmxSlotIdFromPath returns '');
  - the CMX_WORKSPACE variable and the marker-walk are always reported as absent.
  So the resolution ladder in Compilar.Args.pas always ends on rung 5 (source "none"),
  unless --workspace=ROOT is passed, which still works (rung 1, "flag").
  We have no slots on this PC, so nothing is lost.

  CMX_WS_CONTRACT is 0 on purpose: "--version" then shows that this EXE carries
  the stand-in, not a real detection contract. }

interface

const
  CMX_WS_CONTRACT        = 0;
  CMX_WS_ENV_NAME        = 'CMX_WORKSPACE';
  CMX_WS_MARKER_FILENAME = '.cmx-workspace.json';

type
  /// Which rung of the resolution ladder set the workspace
  TCmxWsSource = (cwsrcNone, cwsrcFlag, cwsrcProject, cwsrcEnv, cwsrcMarker);

  /// State of one detection channel
  TCmxWsState = (cwsAbsent, cwsFound, cwsInvalid);

  TCmxWsEnvInfo = record
    State: TCmxWsState;
    RawValue: string;
    SlotId: string;
    Detail: string;
  end;

  TCmxWsMarkerInfo = record
    State: TCmxWsState;
    SlotId: string;
    RootWin: string;
    MarkerPath: string;
    Detail: string;
  end;

  TCmxWsDetection = record
    Env: TCmxWsEnvInfo;
    Marker: TCmxWsMarkerInfo;
    Conflict: Boolean;
  end;

function CmxWsSourceToStr(ASource: TCmxWsSource): string;
function CmxWsStateToStr(AState: TCmxWsState): string;

/// Always '': no path has the shape of a slot here
function CmxSlotIdFromPath(const APath: string): string;

/// Returns the path unchanged (the ladder calls it only after a slot was found)
function CmxSlotRootPath(const APath: string): string;

/// Always "nothing found"
function DetectCmxWorkspace: TCmxWsDetection;
function DetectCmxWorkspaceBounded(const AStartDir: string): TCmxWsDetection;

implementation

function CmxWsSourceToStr(ASource: TCmxWsSource): string;
begin
  case ASource of
    cwsrcFlag:    Result := 'flag';
    cwsrcProject: Result := 'project';
    cwsrcEnv:     Result := 'env';
    cwsrcMarker:  Result := 'marker';
  else
    Result := 'none';
  end;
end;

function CmxWsStateToStr(AState: TCmxWsState): string;
begin
  case AState of
    cwsFound:   Result := 'found';
    cwsInvalid: Result := 'invalid';
  else
    Result := 'absent';
  end;
end;

function CmxSlotIdFromPath(const APath: string): string;
begin
  Result := '';
end;

function CmxSlotRootPath(const APath: string): string;
begin
  Result := APath;
end;

function NoDetection: TCmxWsDetection;
begin
  Result := Default(TCmxWsDetection);   // both channels cwsAbsent, Conflict = False
end;

function DetectCmxWorkspace: TCmxWsDetection;
begin
  Result := NoDetection;
end;

function DetectCmxWorkspaceBounded(const AStartDir: string): TCmxWsDetection;
begin
  Result := NoDetection;
end;

end.
