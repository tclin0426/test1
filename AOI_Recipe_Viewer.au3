; ============================================================
;  AOI Recipe Viewer - AutoIt3
;  解析 .RCP 二進位格式 (Record Size=428, Start=0x811C)
;  作者: Claude  版本: 1.0
; ============================================================
#NoTrayIcon
#include <GUIConstantsEx.au3>
#include <WindowsConstants.au3>
#include <ListViewConstants.au3>
#include <GuiListView.au3>
#include <GuiListBox.au3>
#include <File.au3>
#include <Array.au3>
#include <StringConstants.au3>
#include <StaticConstants.au3>
#include <EditConstants.au3>
#include <ComboConstants.au3>

; ── 全域常數 ─────────────────────────────────────────────────
Global Const $RECORD_SIZE   = 428
Global Const $RECORD_START  = 0x811C
Global Const $HEADER_BASE   = 0x7F6C

; ── 全域資料儲存 ─────────────────────────────────────────────
Global $g_sFolder       = ""
Global $g_iTotal        = 0
Global $g_iBoardX       = 0
Global $g_iBoardY       = 0
Global $g_sFileName     = ""

; 記錄陣列欄位索引
Global Const $F_SEQ        = 0
Global Const $F_ID         = 1
Global Const $F_X          = 2
Global Const $F_Y          = 3
Global Const $F_W          = 4
Global Const $F_H          = 5
Global Const $F_ALGO       = 6
Global Const $F_THRESHI    = 7
Global Const $F_THRESHLO   = 8
Global Const $F_BRIGHT     = 9
Global Const $F_P1         = 10
Global Const $F_P2         = 11
Global Const $F_ARMIN      = 12
Global Const $F_AGMIN      = 13
Global Const $F_ABMIN      = 14
Global Const $F_ARMAX      = 15
Global Const $F_AGMAX      = 16
Global Const $F_ABMAX      = 17
Global Const $FIELD_COUNT  = 18

Global $g_aRecords[1][$FIELD_COUNT]   ; 動態記錄陣列

; ── GUI 控制項 Handle ────────────────────────────────────────
Global $g_hForm, $g_hTxtFolder, $g_hBtnBrowse
Global $g_hLstFiles, $g_hLvData
Global $g_hLblInfo, $g_hLblStatus
Global $g_hBtnExportCSV, $g_hBtnExportTXT
Global $g_hBtnExportAllCSV

; ============================================================
;  主程式入口
; ============================================================
_CreateGUI()
_MainLoop()

; ============================================================
;  建立 GUI
; ============================================================
Func _CreateGUI()
    $g_hForm = GUICreate("AOI Recipe Viewer", 1200, 720, -1, -1)
    GUISetBkColor(0x1A2030)

    ; ── 頂部工具列區 ────────────────────────────────────────
    ; 資料夾標籤
    Local $hLblFolder = GUICtrlCreateLabel("資料夾：", 10, 14, 60, 22)
    GUICtrlSetColor(-1, 0x8090B8)
    GUICtrlSetBkColor(-1, $GUI_BKCOLOR_TRANSPARENT)
    GUICtrlSetFont(-1, 9, 400, 0, "Microsoft JhengHei")

    ; 資料夾路徑輸入框
    $g_hTxtFolder = GUICtrlCreateInput("", 74, 10, 860, 28, $ES_READONLY)
    GUICtrlSetBkColor(-1, 0x161B27)
    GUICtrlSetColor(-1, 0xD0D8F0)
    GUICtrlSetFont(-1, 9, 400, 0, "Consolas")

    ; 瀏覽按鈕
    $g_hBtnBrowse = GUICtrlCreateButton("瀏覽資料夾...", 944, 8, 120, 32)
    GUICtrlSetBkColor(-1, 0x3A6FD6)
    GUICtrlSetColor(-1, 0xFFFFFF)
    GUICtrlSetFont(-1, 9, 700, 0, "Microsoft JhengHei")

    ; ── 左側檔案清單 ─────────────────────────────────────────
    Local $hLblFiles = GUICtrlCreateLabel("RCP 檔案清單", 10, 54, 180, 20)
    GUICtrlSetColor(-1, 0x4F8EF7)
    GUICtrlSetBkColor(-1, $GUI_BKCOLOR_TRANSPARENT)
    GUICtrlSetFont(-1, 9, 700, 0, "Microsoft JhengHei")

    $g_hLstFiles = GUICtrlCreateList("", 10, 76, 210, 560, _
        BitOR($LBS_NOTIFY, $WS_VSCROLL, $WS_BORDER))
    GUICtrlSetBkColor(-1, 0x161B27)
    GUICtrlSetColor(-1, 0xD0D8F0)
    GUICtrlSetFont(-1, 9, 400, 0, "Consolas")

    ; ── 右側資訊區 ───────────────────────────────────────────
    $g_hLblInfo = GUICtrlCreateLabel("請選擇左側 RCP 檔案...", 228, 54, 940, 20)
    GUICtrlSetColor(-1, 0x8090B8)
    GUICtrlSetBkColor(-1, $GUI_BKCOLOR_TRANSPARENT)
    GUICtrlSetFont(-1, 9, 400, 0, "Microsoft JhengHei")

    ; 匯出按鈕群組
    $g_hBtnExportCSV = GUICtrlCreateButton("匯出 CSV", 228, 76, 110, 30)
    GUICtrlSetBkColor(-1, 0x1E6B3A)
    GUICtrlSetColor(-1, 0x4EC994)
    GUICtrlSetFont(-1, 9, 700, 0, "Microsoft JhengHei")
    GUICtrlSetState(-1, $GUI_DISABLE)

    $g_hBtnExportTXT = GUICtrlCreateButton("匯出 TXT", 346, 76, 110, 30)
    GUICtrlSetBkColor(-1, 0x1A3050)
    GUICtrlSetColor(-1, 0x4F8EF7)
    GUICtrlSetFont(-1, 9, 700, 0, "Microsoft JhengHei")
    GUICtrlSetState(-1, $GUI_DISABLE)

    $g_hBtnExportAllCSV = GUICtrlCreateButton("批次匯出全部 CSV", 464, 76, 160, 30)
    GUICtrlSetBkColor(-1, 0x2A2010)
    GUICtrlSetColor(-1, 0xF0B94A)
    GUICtrlSetFont(-1, 9, 700, 0, "Microsoft JhengHei")
    GUICtrlSetState(-1, $GUI_DISABLE)

    ; ── ListView 主資料表 ─────────────────────────────────────
    $g_hLvData = GUICtrlCreateListView( _
        "#|X(um)|Y(um)|W(um)|H(um)|Algo|Bright|ThrHi|ThrLo|P1|P2|R_min|G_min|B_min|R_max|G_max|B_max", _
        228, 114, 960, 522, _
        BitOR($LVS_REPORT, $LVS_SHOWSELALWAYS, $LVS_SINGLESEL), _
        BitOR($WS_EX_CLIENTEDGE, $LVS_EX_GRIDLINES, $LVS_EX_FULLROWSELECT, $LVS_EX_HEADERDRAGDROP))
    GUICtrlSetBkColor(-1, 0x161B27)
    GUICtrlSetColor(-1, 0xD0D8F0)
    GUICtrlSetFont(-1, 8, 400, 0, "Consolas")

    ; 設定欄寬
    Local $aWidths = [48, 82, 82, 72, 72, 58, 68, 68, 68, 58, 58, 56, 56, 56, 56, 56, 56]
    For $i = 0 To UBound($aWidths) - 1
        _GUICtrlListView_SetColumnWidth($g_hLvData, $i, $aWidths[$i])
    Next

    ; ── 狀態列 ───────────────────────────────────────────────
    $g_hLblStatus = GUICtrlCreateLabel("就緒 - 請點擊「瀏覽資料夾」開始", 0, 696, 1200, 22, _
        BitOR($SS_SUNKEN, $SS_LEFT))
    GUICtrlSetBkColor(-1, 0x0F1117)
    GUICtrlSetColor(-1, 0x8090B8)
    GUICtrlSetFont(-1, 8, 400, 0, "Microsoft JhengHei")

    GUISetState(@SW_SHOW, $g_hForm)
EndFunc

; ============================================================
;  主事件迴圈
; ============================================================
Func _MainLoop()
    Local $nMsg, $hCtrl

    While True
        $nMsg = GUIGetMsg()

        Switch $nMsg
            Case $GUI_EVENT_CLOSE
                ExitLoop

            Case $g_hBtnBrowse
                _OnBrowse()

            Case $g_hLstFiles
                _OnFileSelect()

            Case $g_hBtnExportCSV
                _ExportCSV(False)

            Case $g_hBtnExportTXT
                _ExportTXT()

            Case $g_hBtnExportAllCSV
                _BatchExportAllCSV()
        EndSwitch
    WEnd

    GUIDelete($g_hForm)
EndFunc

; ============================================================
;  瀏覽資料夾
; ============================================================
Func _OnBrowse()
    Local $sFolder = FileSelectFolder("選擇含有 .RCP 檔案的資料夾", "")
    If $sFolder = "" Then Return

    $g_sFolder = $sFolder
    GUICtrlSetData($g_hTxtFolder, $sFolder)
    _LoadFileList($sFolder)
EndFunc

; ============================================================
;  載入資料夾內的 RCP 檔案清單
; ============================================================
Func _LoadFileList(ByRef $sFolder)
    GUICtrlSetData($g_hLstFiles, "")

    If Right($sFolder, 1) <> "\" Then $sFolder &= "\"

    Local $aFiles = _FileListToArray($sFolder, "*.RCP", $FLTA_FILES, True)
    Local $iCount = 0

    GUICtrlSetState($g_hBtnExportAllCSV, $GUI_DISABLE)

    If Not @error And IsArray($aFiles) Then
        For $i = 1 To $aFiles[0]
            ; 僅顯示檔名，不含路徑
            GUICtrlSetData($g_hLstFiles, _GetFileName($aFiles[$i]))
            $iCount += 1
        Next
    EndIf

    If $iCount = 0 Then
        _SetStatus("找不到 .RCP 檔案（請確認資料夾路徑）")
        MsgBox(0x40, "提示", "此資料夾內沒有找到 .RCP 檔案")
    Else
        _SetStatus("找到 " & $iCount & " 個 RCP 檔案，點擊檔名載入")
        GUICtrlSetState($g_hBtnExportAllCSV, $GUI_ENABLE)
    EndIf
EndFunc

; ============================================================
;  點選檔案清單 → 解析顯示
; ============================================================
Func _OnFileSelect()
    Local $sName = GUICtrlRead($g_hLstFiles)
    If $sName = "" Then Return

    Local $sPath = $g_sFolder
    If Right($sPath, 1) <> "\" Then $sPath &= "\"
    $sPath &= $sName

    _SetStatus("正在解析: " & $sName & "  ...")
    GUICtrlSetData($g_hLblInfo, "")

    If _ParseRcpFile($sPath) Then
        _DisplayData()
        GUICtrlSetState($g_hBtnExportCSV,  $GUI_ENABLE)
        GUICtrlSetState($g_hBtnExportTXT,  $GUI_ENABLE)
        _SetStatus($sName & "  ▸  " & $g_iTotal & " 筆元件  |  板面 " & _
            _FmtMM($g_iBoardX) & " × " & _FmtMM($g_iBoardY) & " mm")
    Else
        _SetStatus("解析失敗: " & $sName)
    EndIf
EndFunc

; ============================================================
;  解析 RCP 二進位檔案
; ============================================================
Func _ParseRcpFile($sFilePath)
    Local $hFile = FileOpen($sFilePath, 16)   ; 16 = Binary mode
    If $hFile = -1 Then
        MsgBox(0x10, "錯誤", "無法開啟檔案：" & $sFilePath)
        Return False
    EndIf

    ; 讀取全域 Header
    $g_iTotal  = _ReadInt32($hFile, $HEADER_BASE + 0)
    $g_iBoardX = _ReadInt32($hFile, $HEADER_BASE + 24)
    $g_iBoardY = _ReadInt32($hFile, $HEADER_BASE + 28)
    $g_sFileName = _GetFileName($sFilePath)

    If $g_iTotal <= 0 Or $g_iTotal > 100000 Then
        FileClose($hFile)
        MsgBox(0x30, "格式錯誤", "檔案格式不符合，元件數量異常：" & $g_iTotal)
        Return False
    EndIf

    ; 重新分配記錄陣列
    ReDim $g_aRecords[$g_iTotal][$FIELD_COUNT]

    ; 逐筆讀取
    Local $base, $i
    For $i = 0 To $g_iTotal - 1
        $base = $RECORD_START + $i * $RECORD_SIZE

        $g_aRecords[$i][$F_SEQ]     = $i + 1
        $g_aRecords[$i][$F_ID]      = _ReadInt32($hFile, $base + 12)
        $g_aRecords[$i][$F_X]       = _ReadInt32($hFile, $base + 16)
        $g_aRecords[$i][$F_Y]       = _ReadInt32($hFile, $base + 20)
        $g_aRecords[$i][$F_W]       = _ReadInt32($hFile, $base + 24)
        $g_aRecords[$i][$F_H]       = _ReadInt32($hFile, $base + 28)
        $g_aRecords[$i][$F_ALGO]    = _ReadInt32($hFile, $base + 64)
        $g_aRecords[$i][$F_THRESHI] = _ReadInt32($hFile, $base + 72)
        $g_aRecords[$i][$F_THRESHLO]= _ReadInt32($hFile, $base + 76)
        $g_aRecords[$i][$F_BRIGHT]  = _ReadInt32($hFile, $base + 80)
        $g_aRecords[$i][$F_P1]      = _ReadInt32($hFile, $base + 84)
        $g_aRecords[$i][$F_P2]      = _ReadInt32($hFile, $base + 88)
        $g_aRecords[$i][$F_ARMIN]   = _ReadInt32($hFile, $base + 92)
        $g_aRecords[$i][$F_AGMIN]   = _ReadInt32($hFile, $base + 96)
        $g_aRecords[$i][$F_ABMIN]   = _ReadInt32($hFile, $base + 100)
        $g_aRecords[$i][$F_ARMAX]   = _ReadInt32($hFile, $base + 108)
        $g_aRecords[$i][$F_AGMAX]   = _ReadInt32($hFile, $base + 112)
        $g_aRecords[$i][$F_ABMAX]   = _ReadInt32($hFile, $base + 116)
    Next

    FileClose($hFile)
    Return True
EndFunc

; ============================================================
;  從二進位讀取 Int32 (Little-Endian，支援負數)
; ============================================================
Func _ReadInt32($hFile, $lOffset)
    FileSetPos($hFile, $lOffset, 0)   ; 0 = FILE_BEGIN

    Local $raw = FileRead($hFile, 4)
    If @error Or BinaryLen($raw) < 4 Then Return 0

    Local $b0 = Number(BinaryMid($raw, 1, 1))
    Local $b1 = Number(BinaryMid($raw, 2, 1))
    Local $b2 = Number(BinaryMid($raw, 3, 1))
    Local $b3 = Number(BinaryMid($raw, 4, 1))

    ; Little-Endian 組合
    Local $val = $b0 + $b1 * 256 + $b2 * 65536 + $b3 * 16777216

    ; 處理有號數（負值補正）
    If $b3 >= 0x80 Then
        $val -= 4294967296   ; 減去 2^32
    EndIf

    Return $val
EndFunc

; ============================================================
;  顯示資料到 ListView
; ============================================================
Func _DisplayData()
    _GUICtrlListView_BeginUpdate($g_hLvData)
    _GUICtrlListView_DeleteAllItems($g_hLvData)

    ; 更新資訊標籤
    GUICtrlSetData($g_hLblInfo, _
        "檔案: " & $g_sFileName & _
        "   元件數: " & $g_iTotal & _
        "   板面: " & _FmtMM($g_iBoardX) & " × " & _FmtMM($g_iBoardY) & " mm")

    ; 批次填入（效能優化）
    Local $i, $sRow
    For $i = 0 To $g_iTotal - 1
        $sRow = $g_aRecords[$i][$F_SEQ]    & "|" & _
                $g_aRecords[$i][$F_X]      & "|" & _
                $g_aRecords[$i][$F_Y]      & "|" & _
                $g_aRecords[$i][$F_W]      & "|" & _
                $g_aRecords[$i][$F_H]      & "|" & _
                $g_aRecords[$i][$F_ALGO]   & "|" & _
                $g_aRecords[$i][$F_BRIGHT] & "|" & _
                $g_aRecords[$i][$F_THRESHI]& "|" & _
                $g_aRecords[$i][$F_THRESHLO]&"|" & _
                $g_aRecords[$i][$F_P1]     & "|" & _
                $g_aRecords[$i][$F_P2]     & "|" & _
                $g_aRecords[$i][$F_ARMIN]  & "|" & _
                $g_aRecords[$i][$F_AGMIN]  & "|" & _
                $g_aRecords[$i][$F_ABMIN]  & "|" & _
                $g_aRecords[$i][$F_ARMAX]  & "|" & _
                $g_aRecords[$i][$F_AGMAX]  & "|" & _
                $g_aRecords[$i][$F_ABMAX]

        GUICtrlCreateListViewItem($sRow, $g_hLvData)
    Next

    _GUICtrlListView_EndUpdate($g_hLvData)
EndFunc

; ============================================================
;  匯出 CSV（$bBatch=True 時為批次模式，自動命名）
; ============================================================
Func _ExportCSV($bBatch = False, $sSavePath = "")
    If $g_iTotal = 0 Then
        MsgBox(0x40, "提示", "請先載入 RCP 檔案")
        Return False
    EndIf

    Local $sOut = $sSavePath

    If Not $bBatch Then
        ; 互動模式：讓使用者選擇儲存路徑
        Local $sDefault = StringLeft($g_sFileName, StringInStr($g_sFileName, ".", 0, -1) - 1) & ".csv"
        $sOut = FileSaveDialog("匯出 CSV", $g_sFolder, "CSV 檔案 (*.csv)", 18, $sDefault)
        If $sOut = "" Then Return False
        If Not StringInStr($sOut, ".") Then $sOut &= ".csv"
    EndIf

    Local $hFile = FileOpen($sOut, 2 + 128)   ; 2=覆寫, 128=建立目錄
    If $hFile = -1 Then
        MsgBox(0x10, "錯誤", "無法建立檔案：" & $sOut)
        Return False
    EndIf

    ; UTF-8 BOM
    FileWrite($hFile, Chr(0xEF) & Chr(0xBB) & Chr(0xBF))

    ; Header 列
    FileWriteLine($hFile, "#,X(um),Y(um),W(um),H(um),Algo,Brightness,ThreshHi,ThreshLo,P1,P2,R_min,G_min,B_min,R_max,G_max,B_max")

    ; 資料列
    Local $i
    For $i = 0 To $g_iTotal - 1
        FileWriteLine($hFile, _
            $g_aRecords[$i][$F_SEQ]     & "," & _
            $g_aRecords[$i][$F_X]       & "," & _
            $g_aRecords[$i][$F_Y]       & "," & _
            $g_aRecords[$i][$F_W]       & "," & _
            $g_aRecords[$i][$F_H]       & "," & _
            $g_aRecords[$i][$F_ALGO]    & "," & _
            $g_aRecords[$i][$F_BRIGHT]  & "," & _
            $g_aRecords[$i][$F_THRESHI] & "," & _
            $g_aRecords[$i][$F_THRESHLO]& "," & _
            $g_aRecords[$i][$F_P1]      & "," & _
            $g_aRecords[$i][$F_P2]      & "," & _
            $g_aRecords[$i][$F_ARMIN]   & "," & _
            $g_aRecords[$i][$F_AGMIN]   & "," & _
            $g_aRecords[$i][$F_ABMIN]   & "," & _
            $g_aRecords[$i][$F_ARMAX]   & "," & _
            $g_aRecords[$i][$F_AGMAX]   & "," & _
            $g_aRecords[$i][$F_ABMAX])
    Next

    FileClose($hFile)

    If Not $bBatch Then
        _SetStatus("CSV 已匯出：" & $sOut)
        MsgBox(0x40, "完成", "匯出完成！共 " & $g_iTotal & " 筆記錄。" & @CRLF & $sOut)
    EndIf

    Return True
EndFunc

; ============================================================
;  匯出 TXT（固定寬度格式）
; ============================================================
Func _ExportTXT()
    If $g_iTotal = 0 Then
        MsgBox(0x40, "提示", "請先載入 RCP 檔案")
        Return
    EndIf

    Local $sDefault = StringLeft($g_sFileName, StringInStr($g_sFileName, ".", 0, -1) - 1) & ".txt"
    Local $sOut = FileSaveDialog("匯出 TXT", $g_sFolder, "文字檔 (*.txt)", 18, $sDefault)
    If $sOut = "" Then Return
    If Not StringInStr($sOut, ".") Then $sOut &= ".txt"

    Local $hFile = FileOpen($sOut, 2 + 128)
    If $hFile = -1 Then
        MsgBox(0x10, "錯誤", "無法建立檔案：" & $sOut)
        Return
    EndIf

    ; ── 檔頭 ────────────────────────────────────────────────
    FileWriteLine($hFile, "AOI Recipe 解析報告")
    FileWriteLine($hFile, StringFormat("%s", StringRepeat("=", 92)))
    FileWriteLine($hFile, "檔案名稱 : " & $g_sFileName)
    FileWriteLine($hFile, "元件總數 : " & $g_iTotal)
    FileWriteLine($hFile, "板面尺寸 : X=" & $g_iBoardX & " um (" & _FmtMM($g_iBoardX) & " mm)  " & _
                          "Y=" & $g_iBoardY & " um (" & _FmtMM($g_iBoardY) & " mm)")
    FileWriteLine($hFile, "產生時間 : " & @YEAR & "/" & @MON & "/" & @MDAY & " " & @HOUR & ":" & @MIN & ":" & @SEC)
    FileWriteLine($hFile, "")
    FileWriteLine($hFile, StringRepeat("-", 92))

    ; ── 欄位標題（固定寬度）────────────────────────────────
    Local $sHdr = _RPad("  #", 5) & _RPad("X(um)",  9) & _RPad("Y(um)",  9) & _
                  _RPad("W(um)", 8) & _RPad("H(um)", 8) & _RPad("Algo",   7) & _
                  _RPad("Bright",8) & _RPad("ThrHi", 8) & _RPad("ThrLo", 8) & _
                  _RPad("P1",    7) & _RPad("P2",    7) & _RPad("Rmin",   6) & _
                  _RPad("Gmin",  6) & _RPad("Bmin",  6) & _RPad("Rmax",   6) & _
                  _RPad("Gmax",  6) & _RPad("Bmax",  6)
    FileWriteLine($hFile, $sHdr)
    FileWriteLine($hFile, StringRepeat("-", 92))

    ; ── 資料列 ────────────────────────────────────────────
    Local $i, $sRow
    For $i = 0 To $g_iTotal - 1
        $sRow = _RPad($g_aRecords[$i][$F_SEQ],      5) & _
                _RPad($g_aRecords[$i][$F_X],         9) & _
                _RPad($g_aRecords[$i][$F_Y],         9) & _
                _RPad($g_aRecords[$i][$F_W],         8) & _
                _RPad($g_aRecords[$i][$F_H],         8) & _
                _RPad($g_aRecords[$i][$F_ALGO],      7) & _
                _RPad($g_aRecords[$i][$F_BRIGHT],    8) & _
                _RPad($g_aRecords[$i][$F_THRESHI],   8) & _
                _RPad($g_aRecords[$i][$F_THRESHLO],  8) & _
                _RPad($g_aRecords[$i][$F_P1],        7) & _
                _RPad($g_aRecords[$i][$F_P2],        7) & _
                _RPad($g_aRecords[$i][$F_ARMIN],     6) & _
                _RPad($g_aRecords[$i][$F_AGMIN],     6) & _
                _RPad($g_aRecords[$i][$F_ABMIN],     6) & _
                _RPad($g_aRecords[$i][$F_ARMAX],     6) & _
                _RPad($g_aRecords[$i][$F_AGMAX],     6) & _
                _RPad($g_aRecords[$i][$F_ABMAX],     6)
        FileWriteLine($hFile, $sRow)
    Next

    FileWriteLine($hFile, "")
    FileWriteLine($hFile, "共 " & $g_iTotal & " 筆元件記錄")

    FileClose($hFile)
    _SetStatus("TXT 已匯出：" & $sOut)
    MsgBox(0x40, "完成", "TXT 匯出完成！" & @CRLF & $sOut)
EndFunc

; ============================================================
;  批次匯出資料夾內所有 RCP 為 CSV
; ============================================================
Func _BatchExportAllCSV()
    If $g_sFolder = "" Then
        MsgBox(0x40, "提示", "請先選擇資料夾")
        Return
    EndIf

    Local $sFolder = $g_sFolder
    If Right($sFolder, 1) <> "\" Then $sFolder &= "\"

    ; 選擇輸出資料夾
    Local $sOutFolder = FileSelectFolder("選擇 CSV 輸出資料夾", $sFolder)
    If $sOutFolder = "" Then Return
    If Right($sOutFolder, 1) <> "\" Then $sOutFolder &= "\"

    Local $aFiles = _FileListToArray($sFolder, "*.RCP", $FLTA_FILES, True)
    If @error Or Not IsArray($aFiles) Then
        MsgBox(0x30, "提示", "沒有找到 .RCP 檔案")
        Return
    EndIf

    Local $iOK = 0, $iFail = 0
    Local $i

    For $i = 1 To $aFiles[0]
        Local $sRcpPath = $aFiles[$i]
        Local $sBaseName = _GetFileName($sRcpPath)
        $sBaseName = StringLeft($sBaseName, StringInStr($sBaseName, ".", 0, -1) - 1)
        Local $sCsvPath = $sOutFolder & $sBaseName & ".csv"

        _SetStatus("[" & $i & "/" & $aFiles[0] & "] 轉換中: " & _GetFileName($sRcpPath))

        If _ParseRcpFile($sRcpPath) Then
            If _ExportCSV(True, $sCsvPath) Then
                $iOK += 1
            Else
                $iFail += 1
            EndIf
        Else
            $iFail += 1
        EndIf
    Next

    _SetStatus("批次匯出完成：成功 " & $iOK & " 個，失敗 " & $iFail & " 個")
    MsgBox(0x40, "批次匯出完成", _
        "批次匯出結果：" & @CRLF & _
        "  成功：" & $iOK & " 個" & @CRLF & _
        "  失敗：" & $iFail & " 個" & @CRLF & @CRLF & _
        "輸出資料夾：" & $sOutFolder)
EndFunc

; ============================================================
;  輔助函式
; ============================================================

; 靠左補空白（固定寬度欄位）
Func _RPad($v, $n)
    Local $s = String($v)
    If StringLen($s) >= $n Then Return StringLeft($s, $n)
    Return $s & StringRepeat(" ", $n - StringLen($s))
EndFunc

; 格式化 um → mm（保留 3 位小數）
Func _FmtMM($um)
    Return StringFormat("%.3f", $um / 1000)
EndFunc

; 從完整路徑取得檔名
Func _GetFileName($sPath)
    Local $aPath = StringSplit($sPath, "\")
    Return $aPath[$aPath[0]]
EndFunc

; 更新狀態列文字
Func _SetStatus($sMsg)
    GUICtrlSetData($g_hLblStatus, "  " & $sMsg)
EndFunc
