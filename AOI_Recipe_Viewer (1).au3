; ============================================================
;  AOI Recipe Viewer & Editor - AutoIt3
;  解析 / 編輯 / 另存 .RCP 二進位格式
;  Record Size=428, Start=0x811C, Header=0x7F6C
;  版本: 2.0  新增：雙擊編輯、另存新 RCP、修改標記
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

; ── 二進位格式常數 ───────────────────────────────────────────
Global Const $RECORD_SIZE   = 428
Global Const $RECORD_START  = 0x811C
Global Const $HEADER_BASE   = 0x7F6C

; ── 記錄欄位索引 ────────────────────────────────────────────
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

; ── 全域狀態 ────────────────────────────────────────────────
Global $g_sFolder        = ""
Global $g_sFilePath      = ""
Global $g_sFileName      = ""
Global $g_iTotal         = 0
Global $g_iBoardX        = 0
Global $g_iBoardY        = 0
Global $g_bModified      = False
Global $g_aRecords[1][$FIELD_COUNT]
Global $g_hRawBuf        = ""    ; 原始 Binary 緩衝

; ── GUI 控制項 ───────────────────────────────────────────────
Global $g_hForm, $g_hTxtFolder, $g_hBtnBrowse
Global $g_hLstFiles, $g_hLvData
Global $g_hLblInfo, $g_hLblStatus, $g_hLblModified
Global $g_hBtnExportCSV, $g_hBtnExportTXT, $g_hBtnExportAllCSV
Global $g_hBtnSaveRCP, $g_hBtnSaveAsRCP

; ============================================================
;  主程式
; ============================================================
_CreateGUI()
_MainLoop()

; ============================================================
;  建立 GUI
; ============================================================
Func _CreateGUI()
    $g_hForm = GUICreate("AOI Recipe Viewer & Editor  v2.0", 1240, 740, -1, -1)
    GUISetBkColor(0x1A2030)

    ; 頂部資料夾列
    Local $hL = GUICtrlCreateLabel("資料夾：", 10, 14, 62, 22)
    GUICtrlSetColor(-1, 0x8090B8)
    GUICtrlSetBkColor(-1, $GUI_BKCOLOR_TRANSPARENT)
    GUICtrlSetFont(-1, 9, 400, 0, "Microsoft JhengHei")

    $g_hTxtFolder = GUICtrlCreateInput("", 76, 10, 820, 28, $ES_READONLY)
    GUICtrlSetBkColor(-1, 0x161B27)
    GUICtrlSetColor(-1, 0xD0D8F0)
    GUICtrlSetFont(-1, 9, 400, 0, "Consolas")

    $g_hBtnBrowse = GUICtrlCreateButton("瀏覽...", 906, 8, 80, 32)
    GUICtrlSetBkColor(-1, 0x3A6FD6)
    GUICtrlSetColor(-1, 0xFFFFFF)
    GUICtrlSetFont(-1, 9, 700, 0, "Microsoft JhengHei")

    ; 左側清單
    Local $hLF = GUICtrlCreateLabel("RCP 檔案清單", 10, 54, 190, 20)
    GUICtrlSetColor(-1, 0x4F8EF7)
    GUICtrlSetBkColor(-1, $GUI_BKCOLOR_TRANSPARENT)
    GUICtrlSetFont(-1, 9, 700, 0, "Microsoft JhengHei")

    $g_hLstFiles = GUICtrlCreateList("", 10, 76, 215, 592, _
        BitOR($LBS_NOTIFY, $WS_VSCROLL, $WS_BORDER))
    GUICtrlSetBkColor(-1, 0x161B27)
    GUICtrlSetColor(-1, 0xD0D8F0)
    GUICtrlSetFont(-1, 9, 400, 0, "Consolas")

    ; 右側資訊
    $g_hLblInfo = GUICtrlCreateLabel("請選擇左側 RCP 檔案...", 234, 54, 760, 20)
    GUICtrlSetColor(-1, 0x8090B8)
    GUICtrlSetBkColor(-1, $GUI_BKCOLOR_TRANSPARENT)
    GUICtrlSetFont(-1, 9, 400, 0, "Microsoft JhengHei")

    $g_hLblModified = GUICtrlCreateLabel("", 1000, 54, 230, 20)
    GUICtrlSetColor(-1, 0xF0B94A)
    GUICtrlSetBkColor(-1, $GUI_BKCOLOR_TRANSPARENT)
    GUICtrlSetFont(-1, 9, 700, 0, "Microsoft JhengHei")

    ; 按鈕列
    $g_hBtnExportCSV = GUICtrlCreateButton("匯出 CSV", 234, 78, 100, 28)
    GUICtrlSetBkColor(-1, 0x1E6B3A)
    GUICtrlSetColor(-1, 0x4EC994)
    GUICtrlSetFont(-1, 9, 700, 0, "Microsoft JhengHei")
    GUICtrlSetState(-1, $GUI_DISABLE)

    $g_hBtnExportTXT = GUICtrlCreateButton("匯出 TXT", 342, 78, 100, 28)
    GUICtrlSetBkColor(-1, 0x1A3050)
    GUICtrlSetColor(-1, 0x4F8EF7)
    GUICtrlSetFont(-1, 9, 700, 0, "Microsoft JhengHei")
    GUICtrlSetState(-1, $GUI_DISABLE)

    $g_hBtnExportAllCSV = GUICtrlCreateButton("批次匯出全部", 450, 78, 120, 28)
    GUICtrlSetBkColor(-1, 0x2A2010)
    GUICtrlSetColor(-1, 0xF0B94A)
    GUICtrlSetFont(-1, 9, 700, 0, "Microsoft JhengHei")
    GUICtrlSetState(-1, $GUI_DISABLE)

    $g_hBtnSaveRCP = GUICtrlCreateButton("覆蓋存檔 RCP", 700, 78, 130, 28)
    GUICtrlSetBkColor(-1, 0x3A1A1A)
    GUICtrlSetColor(-1, 0xE05A5A)
    GUICtrlSetFont(-1, 9, 700, 0, "Microsoft JhengHei")
    GUICtrlSetState(-1, $GUI_DISABLE)

    $g_hBtnSaveAsRCP = GUICtrlCreateButton("另存新 RCP...", 838, 78, 130, 28)
    GUICtrlSetBkColor(-1, 0x1A3020)
    GUICtrlSetColor(-1, 0x4EC994)
    GUICtrlSetFont(-1, 9, 700, 0, "Microsoft JhengHei")
    GUICtrlSetState(-1, $GUI_DISABLE)

    ; ListView
    $g_hLvData = GUICtrlCreateListView( _
        "#|X(um)|Y(um)|W(um)|H(um)|Algo|Bright|ThrHi|ThrLo|P1|P2|R_min|G_min|B_min|R_max|G_max|B_max", _
        234, 114, 994, 550, _
        BitOR($LVS_REPORT, $LVS_SHOWSELALWAYS, $LVS_SINGLESEL), _
        BitOR($WS_EX_CLIENTEDGE, $LVS_EX_GRIDLINES, $LVS_EX_FULLROWSELECT))
    GUICtrlSetBkColor(-1, 0x161B27)
    GUICtrlSetColor(-1, 0xD0D8F0)
    GUICtrlSetFont(-1, 8, 400, 0, "Consolas")

    Local $aW = [46, 80, 80, 72, 72, 56, 66, 66, 66, 56, 56, 54, 54, 54, 54, 54, 54]
    Local $ci
    For $ci = 0 To UBound($aW) - 1
        _GUICtrlListView_SetColumnWidth($g_hLvData, $ci, $aW[$ci])
    Next

    ; 狀態列
    $g_hLblStatus = GUICtrlCreateLabel("就緒 - 請點擊「瀏覽」開始", 0, 718, 1240, 22, _
        BitOR($SS_SUNKEN, $SS_LEFT))
    GUICtrlSetBkColor(-1, 0x0F1117)
    GUICtrlSetColor(-1, 0x8090B8)
    GUICtrlSetFont(-1, 8, 400, 0, "Microsoft JhengHei")

    GUISetState(@SW_SHOW, $g_hForm)
    GUIRegisterMsg($WM_NOTIFY, "_WM_NOTIFY")
EndFunc

; ============================================================
;  主事件迴圈
; ============================================================
Func _MainLoop()
    Local $nMsg
    While True
        $nMsg = GUIGetMsg()
        Switch $nMsg
            Case $GUI_EVENT_CLOSE
                If $g_bModified Then
                    Local $r = MsgBox(0x23, "尚有未存變更", "有修改尚未存檔，確定離開？" & @CRLF & "(「是」先另存再離開)")
                    If $r = 2 Then ContinueLoop
                    If $r = 6 Then _SaveAsRCP()
                EndIf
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
            Case $g_hBtnSaveRCP
                _SaveRCP()
            Case $g_hBtnSaveAsRCP
                _SaveAsRCP()
        EndSwitch
    WEnd
    GUIDelete($g_hForm)
EndFunc

; ============================================================
;  捕捉 ListView 雙擊 (NM_DBLCLK = -3)
; ============================================================
Func _WM_NOTIFY($hWnd, $iMsg, $iwParam, $ilParam)
    #forceref $hWnd, $iMsg, $iwParam
    Local $tNMHDR   = DllStructCreate("hwnd hWndFrom;uint_ptr IDFrom;int Code", $ilParam)
    Local $hFrom    = DllStructGetData($tNMHDR, "hWndFrom")
    Local $iCode    = DllStructGetData($tNMHDR, "Code")
    If $hFrom = GUICtrlGetHandle($g_hLvData) And $iCode = -3 Then
        _OnEditRow()
    EndIf
    Return $GUI_RUNDEFMSG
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
;  載入資料夾 RCP 清單
; ============================================================
Func _LoadFileList(ByRef $sFolder)
    GUICtrlSetData($g_hLstFiles, "")
    If StringRight($sFolder, 1) <> "\" Then $sFolder &= "\"
    Local $aFiles = _FileListToArray($sFolder, "*.RCP", $FLTA_FILES, True)
    Local $iCount = 0
    GUICtrlSetState($g_hBtnExportAllCSV, $GUI_DISABLE)
    If Not @error And IsArray($aFiles) Then
        For $i = 1 To $aFiles[0]
            GUICtrlSetData($g_hLstFiles, _GetFileName($aFiles[$i]))
            $iCount += 1
        Next
    EndIf
    If $iCount = 0 Then
        _SetStatus("找不到 .RCP 檔案")
        MsgBox(0x40, "提示", "此資料夾內沒有找到 .RCP 檔案")
    Else
        _SetStatus("找到 " & $iCount & " 個 RCP 檔案  |  點擊載入，雙擊列可編輯")
        GUICtrlSetState($g_hBtnExportAllCSV, $GUI_ENABLE)
    EndIf
EndFunc

; ============================================================
;  點選檔案 → 解析
; ============================================================
Func _OnFileSelect()
    Local $sName = GUICtrlRead($g_hLstFiles)
    If $sName = "" Then Return
    If $g_bModified Then
        Local $r = MsgBox(0x23, "尚有未存變更", "有修改尚未存檔，確定切換檔案？" & @CRLF & "(「是」先另存再切換)")
        If $r = 2 Then Return
        If $r = 6 Then _SaveAsRCP()
    EndIf
    Local $sPath = $g_sFolder
    If StringRight($sPath, 1) <> "\" Then $sPath &= "\"
    $sPath &= $sName
    _SetStatus("正在解析: " & $sName & " ...")
    If _ParseRcpFile($sPath) Then
        $g_sFilePath = $sPath
        $g_bModified = False
        _SetModifiedMark()
        _DisplayData()
        GUICtrlSetState($g_hBtnExportCSV,  $GUI_ENABLE)
        GUICtrlSetState($g_hBtnExportTXT,  $GUI_ENABLE)
        GUICtrlSetState($g_hBtnSaveRCP,    $GUI_ENABLE)
        GUICtrlSetState($g_hBtnSaveAsRCP,  $GUI_ENABLE)
        _SetStatus($sName & "  |  " & $g_iTotal & " 筆  |  板面 " & _
            _FmtMM($g_iBoardX) & " x " & _FmtMM($g_iBoardY) & " mm  |  雙擊列可編輯")
    Else
        _SetStatus("解析失敗: " & $sName)
    EndIf
EndFunc

; ============================================================
;  雙擊 → 編輯對話框
; ============================================================
Func _OnEditRow()
    If $g_iTotal = 0 Then Return
    Local $iRow = _GUICtrlListView_GetSelectedIndices($g_hLvData)
    If $iRow = "" Then Return
    $iRow = Int($iRow)

    ; 欄位對照（16 個可編輯欄位）
    Local $aFldIdx[16]  = [$F_X,$F_Y,$F_W,$F_H,$F_ALGO,$F_BRIGHT,$F_THRESHI,$F_THRESHLO, _
                           $F_P1,$F_P2,$F_ARMIN,$F_AGMIN,$F_ABMIN,$F_ARMAX,$F_AGMAX,$F_ABMAX]
    Local $aFldName[16] = ["X (um)","Y (um)","W (um)","H (um)", _
                           "Algo","Brightness","ThreshHi","ThreshLo", _
                           "P1","P2","R_min","G_min","B_min","R_max","G_max","B_max"]

    Local $hDlg = GUICreate("編輯元件 #" & ($iRow + 1), 440, 570, -1, -1, _
        BitOR($WS_POPUP, $WS_CAPTION, $WS_SYSMENU), $WS_EX_DLGMODALFRAME, $g_hForm)
    GUISetBkColor(0x1A2030)

    Local $hTitle = GUICtrlCreateLabel("元件 #" & ($iRow + 1) & " 參數編輯", 16, 12, 410, 24)
    GUICtrlSetColor(-1, 0x4F8EF7)
    GUICtrlSetBkColor(-1, $GUI_BKCOLOR_TRANSPARENT)
    GUICtrlSetFont(-1, 11, 700, 0, "Microsoft JhengHei")

    Local $hHint = GUICtrlCreateLabel("所有欄位須為整數，修改後點「確認儲存」", 16, 38, 410, 18)
    GUICtrlSetColor(-1, 0x8090B8)
    GUICtrlSetBkColor(-1, $GUI_BKCOLOR_TRANSPARENT)
    GUICtrlSetFont(-1, 8, 400, 0, "Microsoft JhengHei")

    Local $aCtrl[16]
    Local $fi, $col, $row
    For $fi = 0 To 15
        $col = Mod($fi, 2)
        $row = Int($fi / 2)
        Local $lx = 16  + $col * 210
        Local $ly = 64  + $row * 54

        Local $hLbl = GUICtrlCreateLabel($aFldName[$fi] & "：", $lx, $ly, 200, 18)
        GUICtrlSetColor(-1, 0x8090B8)
        GUICtrlSetBkColor(-1, $GUI_BKCOLOR_TRANSPARENT)
        GUICtrlSetFont(-1, 8, 400, 0, "Microsoft JhengHei")

        $aCtrl[$fi] = GUICtrlCreateInput($g_aRecords[$iRow][$aFldIdx[$fi]], $lx, $ly + 20, 190, 26)
        GUICtrlSetBkColor(-1, 0x0F1825)
        GUICtrlSetColor(-1, 0xD0D8F0)
        GUICtrlSetFont(-1, 9, 400, 0, "Consolas")
    Next

    Local $hBtnOK     = GUICtrlCreateButton("確認儲存", 100, 510, 120, 36)
    GUICtrlSetBkColor(-1, 0x1E4A1E)
    GUICtrlSetColor(-1, 0x4EC994)
    GUICtrlSetFont(-1, 10, 700, 0, "Microsoft JhengHei")

    Local $hBtnCancel = GUICtrlCreateButton("取消", 240, 510, 100, 36)
    GUICtrlSetBkColor(-1, 0x2A1A1A)
    GUICtrlSetColor(-1, 0xE05A5A)
    GUICtrlSetFont(-1, 10, 700, 0, "Microsoft JhengHei")

    GUISetState(@SW_SHOW, $hDlg)

    Local $bChanged = False
    While True
        Local $nMsg = GUIGetMsg()
        If $nMsg = $GUI_EVENT_CLOSE Or $nMsg = $hBtnCancel Then
            ExitLoop
        ElseIf $nMsg = $hBtnOK Then
            Local $bValid = True
            For $fi = 0 To 15
                If Not StringIsInt(GUICtrlRead($aCtrl[$fi])) Then
                    MsgBox(0x30, "輸入錯誤", "「" & $aFldName[$fi] & "」必須為整數！")
                    $bValid = False
                    ExitLoop
                EndIf
            Next
            If $bValid Then
                For $fi = 0 To 15
                    $g_aRecords[$iRow][$aFldIdx[$fi]] = Int(GUICtrlRead($aCtrl[$fi]))
                Next
                $bChanged = True
                ExitLoop
            EndIf
        EndIf
    WEnd

    GUIDelete($hDlg)

    If $bChanged Then
        _RefreshListViewRow($iRow)
        $g_bModified = True
        _SetModifiedMark()
        _SetStatus("元件 #" & ($iRow + 1) & " 已修改  |  請記得存檔（另存新 RCP 或覆蓋存檔）")
    EndIf
EndFunc

; ============================================================
;  更新單一 ListView 列
; ============================================================
Func _RefreshListViewRow($iRow)
    Local $aFldOrder[16] = [$F_X,$F_Y,$F_W,$F_H,$F_ALGO,$F_BRIGHT,$F_THRESHI,$F_THRESHLO, _
                             $F_P1,$F_P2,$F_ARMIN,$F_AGMIN,$F_ABMIN,$F_ARMAX,$F_AGMAX,$F_ABMAX]
    Local $ci
    For $ci = 0 To 15
        _GUICtrlListView_SetItemText($g_hLvData, $iRow, $g_aRecords[$iRow][$aFldOrder[$ci]], $ci + 1)
    Next
    _GUICtrlListView_SetItemSelected($g_hLvData, $iRow, True)
    _GUICtrlListView_EnsureVisible($g_hLvData, $iRow)
EndFunc

; ============================================================
;  標題列修改標記
; ============================================================
Func _SetModifiedMark()
    If $g_bModified Then
        GUICtrlSetData($g_hLblModified, "★ [已修改，尚未存檔]")
        WinSetTitle($g_hForm, "", "AOI Recipe Viewer & Editor  v2.0  [已修改]")
    Else
        GUICtrlSetData($g_hLblModified, "")
        WinSetTitle($g_hForm, "", "AOI Recipe Viewer & Editor  v2.0")
    EndIf
EndFunc

; ============================================================
;  解析 RCP（同時保留原始 Binary Buffer 供回寫使用）
; ============================================================
Func _ParseRcpFile($sFilePath)
    Local $hFile = FileOpen($sFilePath, 16)  ; 16 = binary
    If $hFile = -1 Then
        MsgBox(0x10, "錯誤", "無法開啟：" & $sFilePath)
        Return False
    EndIf

    ; 保留原始 buffer
    FileSetPos($hFile, 0, 0)
    $g_hRawBuf = FileRead($hFile)

    $g_iTotal  = _ReadInt32($hFile, $HEADER_BASE + 0)
    $g_iBoardX = _ReadInt32($hFile, $HEADER_BASE + 24)
    $g_iBoardY = _ReadInt32($hFile, $HEADER_BASE + 28)
    $g_sFileName = _GetFileName($sFilePath)

    If $g_iTotal <= 0 Or $g_iTotal > 100000 Then
        FileClose($hFile)
        MsgBox(0x30, "格式錯誤", "元件數量異常：" & $g_iTotal)
        Return False
    EndIf

    ReDim $g_aRecords[$g_iTotal][$FIELD_COUNT]

    Local $base, $i
    For $i = 0 To $g_iTotal - 1
        $base = $RECORD_START + $i * $RECORD_SIZE
        $g_aRecords[$i][$F_SEQ]      = $i + 1
        $g_aRecords[$i][$F_ID]       = _ReadInt32($hFile, $base + 12)
        $g_aRecords[$i][$F_X]        = _ReadInt32($hFile, $base + 16)
        $g_aRecords[$i][$F_Y]        = _ReadInt32($hFile, $base + 20)
        $g_aRecords[$i][$F_W]        = _ReadInt32($hFile, $base + 24)
        $g_aRecords[$i][$F_H]        = _ReadInt32($hFile, $base + 28)
        $g_aRecords[$i][$F_ALGO]     = _ReadInt32($hFile, $base + 64)
        $g_aRecords[$i][$F_THRESHI]  = _ReadInt32($hFile, $base + 72)
        $g_aRecords[$i][$F_THRESHLO] = _ReadInt32($hFile, $base + 76)
        $g_aRecords[$i][$F_BRIGHT]   = _ReadInt32($hFile, $base + 80)
        $g_aRecords[$i][$F_P1]       = _ReadInt32($hFile, $base + 84)
        $g_aRecords[$i][$F_P2]       = _ReadInt32($hFile, $base + 88)
        $g_aRecords[$i][$F_ARMIN]    = _ReadInt32($hFile, $base + 92)
        $g_aRecords[$i][$F_AGMIN]    = _ReadInt32($hFile, $base + 96)
        $g_aRecords[$i][$F_ABMIN]    = _ReadInt32($hFile, $base + 100)
        $g_aRecords[$i][$F_ARMAX]    = _ReadInt32($hFile, $base + 108)
        $g_aRecords[$i][$F_AGMAX]    = _ReadInt32($hFile, $base + 112)
        $g_aRecords[$i][$F_ABMAX]    = _ReadInt32($hFile, $base + 116)
    Next

    FileClose($hFile)
    Return True
EndFunc

; ============================================================
;  讀取 Int32 Little-Endian（支援負數）
; ============================================================
Func _ReadInt32($hFile, $lOffset)
    FileSetPos($hFile, $lOffset, 0)
    Local $raw = FileRead($hFile, 4)
    If @error Or BinaryLen($raw) < 4 Then Return 0
    Local $b0 = Number(BinaryMid($raw, 1, 1))
    Local $b1 = Number(BinaryMid($raw, 2, 1))
    Local $b2 = Number(BinaryMid($raw, 3, 1))
    Local $b3 = Number(BinaryMid($raw, 4, 1))
    Local $val = $b0 + $b1 * 256 + $b2 * 65536 + $b3 * 16777216
    If $b3 >= 0x80 Then $val -= 4294967296
    Return $val
EndFunc

; ============================================================
;  覆蓋存檔
; ============================================================
Func _SaveRCP()
    If $g_iTotal = 0 Then Return
    If Not $g_bModified Then
        MsgBox(0x40, "提示", "目前沒有任何修改。")
        Return
    EndIf
    Local $r = MsgBox(0x34, "確認覆蓋", "確定覆蓋原始檔案？建議先備份！" & @CRLF & @CRLF & $g_sFilePath)
    If $r <> 6 Then Return
    _WriteRcpFile($g_sFilePath)
EndFunc

; ============================================================
;  另存新 RCP
; ============================================================
Func _SaveAsRCP()
    If $g_iTotal = 0 Then Return
    Local $sBase    = StringLeft($g_sFileName, StringInStr($g_sFileName, ".", 0, -1) - 1)
    Local $sDefault = $sBase & "_edit.RCP"
    Local $sOut = FileSaveDialog("另存新 RCP", $g_sFolder, "RCP 檔案 (*.RCP)", 18, $sDefault)
    If $sOut = "" Then Return
    If Not StringInStr($sOut, ".") Then $sOut &= ".RCP"

    If _WriteRcpFile($sOut) Then
        $g_sFilePath = $sOut
        $g_sFileName = _GetFileName($sOut)
        ; 若儲存在同一資料夾，更新清單
        Local $sDir = StringLeft($sOut, StringInStr($sOut, "\", 0, -1))
        If $sDir = $g_sFolder Or $sDir = $g_sFolder & "\" Then
            _LoadFileList($g_sFolder)
        EndIf
    EndIf
EndFunc

; ============================================================
;  核心寫出函式：以原始 Buffer 為基礎，回寫修改的欄位
; ============================================================
Func _WriteRcpFile($sOutPath)
    If BinaryLen($g_hRawBuf) = 0 Then
        MsgBox(0x10, "錯誤", "原始緩衝區為空，請重新載入檔案")
        Return False
    EndIf

    Local $iSize = BinaryLen($g_hRawBuf)
    Local $tBuf  = DllStructCreate("byte[" & $iSize & "]")
    DllStructSetData($tBuf, 1, $g_hRawBuf)

    ; 將記憶體中的修改寫回 Buffer
    Local $i, $base
    For $i = 0 To $g_iTotal - 1
        $base = $RECORD_START + $i * $RECORD_SIZE
        _WriteI32($tBuf, $base + 12,  $g_aRecords[$i][$F_ID])
        _WriteI32($tBuf, $base + 16,  $g_aRecords[$i][$F_X])
        _WriteI32($tBuf, $base + 20,  $g_aRecords[$i][$F_Y])
        _WriteI32($tBuf, $base + 24,  $g_aRecords[$i][$F_W])
        _WriteI32($tBuf, $base + 28,  $g_aRecords[$i][$F_H])
        _WriteI32($tBuf, $base + 64,  $g_aRecords[$i][$F_ALGO])
        _WriteI32($tBuf, $base + 72,  $g_aRecords[$i][$F_THRESHI])
        _WriteI32($tBuf, $base + 76,  $g_aRecords[$i][$F_THRESHLO])
        _WriteI32($tBuf, $base + 80,  $g_aRecords[$i][$F_BRIGHT])
        _WriteI32($tBuf, $base + 84,  $g_aRecords[$i][$F_P1])
        _WriteI32($tBuf, $base + 88,  $g_aRecords[$i][$F_P2])
        _WriteI32($tBuf, $base + 92,  $g_aRecords[$i][$F_ARMIN])
        _WriteI32($tBuf, $base + 96,  $g_aRecords[$i][$F_AGMIN])
        _WriteI32($tBuf, $base + 100, $g_aRecords[$i][$F_ABMIN])
        _WriteI32($tBuf, $base + 108, $g_aRecords[$i][$F_ARMAX])
        _WriteI32($tBuf, $base + 112, $g_aRecords[$i][$F_AGMAX])
        _WriteI32($tBuf, $base + 116, $g_aRecords[$i][$F_ABMAX])
    Next

    ; 寫出二進位檔案
    Local $hOut = FileOpen($sOutPath, 2 + 16)  ; 2=覆寫, 16=Binary
    If $hOut = -1 Then
        MsgBox(0x10, "錯誤", "無法寫入：" & $sOutPath)
        Return False
    EndIf
    FileWrite($hOut, DllStructGetData($tBuf, 1))
    FileClose($hOut)

    $g_bModified = False
    _SetModifiedMark()
    _SetStatus("RCP 已儲存：" & $sOutPath)
    MsgBox(0x40, "完成", "RCP 檔案已儲存！" & @CRLF & $sOutPath)
    Return True
EndFunc

; ============================================================
;  寫入 Int32 到 DllStruct（Little-Endian，支援負數）
; ============================================================
Func _WriteI32(ByRef $tBuf, $iOfs, $iVal)
    If $iVal < 0 Then $iVal += 4294967296
    Local $b0 = Mod($iVal, 256)
    $iVal = Int($iVal / 256)
    Local $b1 = Mod($iVal, 256)
    $iVal = Int($iVal / 256)
    Local $b2 = Mod($iVal, 256)
    $iVal = Int($iVal / 256)
    Local $b3 = Mod($iVal, 256)
    ; DllStruct 位置從 1 開始
    DllStructSetData($tBuf, 1, $b0, $iOfs + 1)
    DllStructSetData($tBuf, 1, $b1, $iOfs + 2)
    DllStructSetData($tBuf, 1, $b2, $iOfs + 3)
    DllStructSetData($tBuf, 1, $b3, $iOfs + 4)
EndFunc

; ============================================================
;  顯示資料到 ListView
; ============================================================
Func _DisplayData()
    _GUICtrlListView_BeginUpdate($g_hLvData)
    _GUICtrlListView_DeleteAllItems($g_hLvData)

    GUICtrlSetData($g_hLblInfo, _
        "檔案: " & $g_sFileName & _
        "   元件數: " & $g_iTotal & _
        "   板面: " & _FmtMM($g_iBoardX) & " x " & _FmtMM($g_iBoardY) & " mm")

    Local $i, $sRow
    For $i = 0 To $g_iTotal - 1
        $sRow = $g_aRecords[$i][$F_SEQ]      & "|" & _
                $g_aRecords[$i][$F_X]        & "|" & _
                $g_aRecords[$i][$F_Y]        & "|" & _
                $g_aRecords[$i][$F_W]        & "|" & _
                $g_aRecords[$i][$F_H]        & "|" & _
                $g_aRecords[$i][$F_ALGO]     & "|" & _
                $g_aRecords[$i][$F_BRIGHT]   & "|" & _
                $g_aRecords[$i][$F_THRESHI]  & "|" & _
                $g_aRecords[$i][$F_THRESHLO] & "|" & _
                $g_aRecords[$i][$F_P1]       & "|" & _
                $g_aRecords[$i][$F_P2]       & "|" & _
                $g_aRecords[$i][$F_ARMIN]    & "|" & _
                $g_aRecords[$i][$F_AGMIN]    & "|" & _
                $g_aRecords[$i][$F_ABMIN]    & "|" & _
                $g_aRecords[$i][$F_ARMAX]    & "|" & _
                $g_aRecords[$i][$F_AGMAX]    & "|" & _
                $g_aRecords[$i][$F_ABMAX]
        GUICtrlCreateListViewItem($sRow, $g_hLvData)
    Next
    _GUICtrlListView_EndUpdate($g_hLvData)
EndFunc

; ============================================================
;  匯出 CSV
; ============================================================
Func _ExportCSV($bBatch = False, $sSavePath = "")
    If $g_iTotal = 0 Then
        MsgBox(0x40, "提示", "請先載入 RCP 檔案")
        Return False
    EndIf
    Local $sOut = $sSavePath
    If Not $bBatch Then
        Local $sBase = StringLeft($g_sFileName, StringInStr($g_sFileName, ".", 0, -1) - 1)
        $sOut = FileSaveDialog("匯出 CSV", $g_sFolder, "CSV 檔案 (*.csv)", 18, $sBase & ".csv")
        If $sOut = "" Then Return False
        If Not StringInStr($sOut, ".") Then $sOut &= ".csv"
    EndIf
    Local $hFile = FileOpen($sOut, 2 + 128)
    If $hFile = -1 Then
        MsgBox(0x10, "錯誤", "無法建立：" & $sOut)
        Return False
    EndIf
    FileWrite($hFile, Chr(0xEF) & Chr(0xBB) & Chr(0xBF))
    FileWriteLine($hFile, "#,X(um),Y(um),W(um),H(um),Algo,Brightness,ThreshHi,ThreshLo,P1,P2,R_min,G_min,B_min,R_max,G_max,B_max")
    Local $i
    For $i = 0 To $g_iTotal - 1
        FileWriteLine($hFile, _
            $g_aRecords[$i][$F_SEQ]      & "," & $g_aRecords[$i][$F_X]       & "," & _
            $g_aRecords[$i][$F_Y]        & "," & $g_aRecords[$i][$F_W]       & "," & _
            $g_aRecords[$i][$F_H]        & "," & $g_aRecords[$i][$F_ALGO]    & "," & _
            $g_aRecords[$i][$F_BRIGHT]   & "," & $g_aRecords[$i][$F_THRESHI] & "," & _
            $g_aRecords[$i][$F_THRESHLO] & "," & $g_aRecords[$i][$F_P1]      & "," & _
            $g_aRecords[$i][$F_P2]       & "," & $g_aRecords[$i][$F_ARMIN]   & "," & _
            $g_aRecords[$i][$F_AGMIN]    & "," & $g_aRecords[$i][$F_ABMIN]   & "," & _
            $g_aRecords[$i][$F_ARMAX]    & "," & $g_aRecords[$i][$F_AGMAX]   & "," & _
            $g_aRecords[$i][$F_ABMAX])
    Next
    FileClose($hFile)
    If Not $bBatch Then
        _SetStatus("CSV 已匯出：" & $sOut)
        MsgBox(0x40, "完成", "匯出完成！共 " & $g_iTotal & " 筆。" & @CRLF & $sOut)
    EndIf
    Return True
EndFunc

; ============================================================
;  匯出 TXT
; ============================================================
Func _ExportTXT()
    If $g_iTotal = 0 Then
        MsgBox(0x40, "提示", "請先載入 RCP 檔案")
        Return
    EndIf
    Local $sBase = StringLeft($g_sFileName, StringInStr($g_sFileName, ".", 0, -1) - 1)
    Local $sOut  = FileSaveDialog("匯出 TXT", $g_sFolder, "文字檔 (*.txt)", 18, $sBase & ".txt")
    If $sOut = "" Then Return
    If Not StringInStr($sOut, ".") Then $sOut &= ".txt"
    Local $hFile = FileOpen($sOut, 2 + 128)
    If $hFile = -1 Then
        MsgBox(0x10, "錯誤", "無法建立：" & $sOut)
        Return
    EndIf
    FileWriteLine($hFile, "AOI Recipe 解析報告")
    FileWriteLine($hFile, _StrRep("=", 92))
    FileWriteLine($hFile, "檔案名稱 : " & $g_sFileName)
    FileWriteLine($hFile, "元件總數 : " & $g_iTotal)
    FileWriteLine($hFile, "板面尺寸 : X=" & $g_iBoardX & " um (" & _FmtMM($g_iBoardX) & " mm)  " & _
                          "Y=" & $g_iBoardY & " um (" & _FmtMM($g_iBoardY) & " mm)")
    FileWriteLine($hFile, "產生時間 : " & @YEAR & "/" & @MON & "/" & @MDAY & " " & @HOUR & ":" & @MIN & ":" & @SEC)
    FileWriteLine($hFile, "")
    FileWriteLine($hFile, _StrRep("-", 92))
    Local $sHdr = _RPad("  #",5) & _RPad("X(um)",9) & _RPad("Y(um)",9) & _
                  _RPad("W(um)",8) & _RPad("H(um)",8) & _RPad("Algo",7) & _
                  _RPad("Bright",8) & _RPad("ThrHi",8) & _RPad("ThrLo",8) & _
                  _RPad("P1",7) & _RPad("P2",7) & _RPad("Rmin",6) & _
                  _RPad("Gmin",6) & _RPad("Bmin",6) & _RPad("Rmax",6) & _
                  _RPad("Gmax",6) & _RPad("Bmax",6)
    FileWriteLine($hFile, $sHdr)
    FileWriteLine($hFile, _StrRep("-", 92))
    Local $i, $sRow
    For $i = 0 To $g_iTotal - 1
        $sRow = _RPad($g_aRecords[$i][$F_SEQ],5) & _
                _RPad($g_aRecords[$i][$F_X],9)    & _RPad($g_aRecords[$i][$F_Y],9) & _
                _RPad($g_aRecords[$i][$F_W],8)    & _RPad($g_aRecords[$i][$F_H],8) & _
                _RPad($g_aRecords[$i][$F_ALGO],7) & _RPad($g_aRecords[$i][$F_BRIGHT],8) & _
                _RPad($g_aRecords[$i][$F_THRESHI],8) & _RPad($g_aRecords[$i][$F_THRESHLO],8) & _
                _RPad($g_aRecords[$i][$F_P1],7)   & _RPad($g_aRecords[$i][$F_P2],7) & _
                _RPad($g_aRecords[$i][$F_ARMIN],6) & _RPad($g_aRecords[$i][$F_AGMIN],6) & _
                _RPad($g_aRecords[$i][$F_ABMIN],6) & _RPad($g_aRecords[$i][$F_ARMAX],6) & _
                _RPad($g_aRecords[$i][$F_AGMAX],6) & _RPad($g_aRecords[$i][$F_ABMAX],6)
        FileWriteLine($hFile, $sRow)
    Next
    FileWriteLine($hFile, "")
    FileWriteLine($hFile, "共 " & $g_iTotal & " 筆元件記錄")
    FileClose($hFile)
    _SetStatus("TXT 已匯出：" & $sOut)
    MsgBox(0x40, "完成", "TXT 匯出完成！" & @CRLF & $sOut)
EndFunc

; ============================================================
;  批次匯出全部 CSV
; ============================================================
Func _BatchExportAllCSV()
    If $g_sFolder = "" Then
        MsgBox(0x40, "提示", "請先選擇資料夾")
        Return
    EndIf
    Local $sFolder = $g_sFolder
    If StringRight($sFolder, 1) <> "\" Then $sFolder &= "\"
    Local $sOutFolder = FileSelectFolder("選擇 CSV 輸出資料夾", $sFolder)
    If $sOutFolder = "" Then Return
    If StringRight($sOutFolder, 1) <> "\" Then $sOutFolder &= "\"
    Local $aFiles = _FileListToArray($sFolder, "*.RCP", $FLTA_FILES, True)
    If @error Or Not IsArray($aFiles) Then
        MsgBox(0x30, "提示", "沒有找到 .RCP 檔案")
        Return
    EndIf
    Local $iOK = 0, $iFail = 0, $i
    For $i = 1 To $aFiles[0]
        Local $sBase = _GetFileName($aFiles[$i])
        $sBase = StringLeft($sBase, StringInStr($sBase, ".", 0, -1) - 1)
        _SetStatus("[" & $i & "/" & $aFiles[0] & "] 轉換中: " & _GetFileName($aFiles[$i]))
        If _ParseRcpFile($aFiles[$i]) Then
            If _ExportCSV(True, $sOutFolder & $sBase & ".csv") Then
                $iOK += 1
            Else
                $iFail += 1
            EndIf
        Else
            $iFail += 1
        EndIf
    Next
    _SetStatus("批次完成：成功 " & $iOK & " 個，失敗 " & $iFail & " 個")
    MsgBox(0x40, "完成", "成功：" & $iOK & " 個  /  失敗：" & $iFail & " 個" & @CRLF & $sOutFolder)
EndFunc

; ============================================================
;  輔助函式
; ============================================================
Func _RPad($v, $n)
    Local $s = String($v)
    If StringLen($s) >= $n Then Return StringLeft($s, $n)
    Return $s & _StrRep(" ", $n - StringLen($s))
EndFunc

Func _FmtMM($um)
    Local $neg = ""
    If $um < 0 Then
        $neg = "-"
        $um  = -$um
    EndIf
    Return $neg & Int($um / 1000) & "." & StringRight("000" & Mod($um, 1000), 3)
EndFunc

Func _StrRep($sChar, $n)
    Local $s = "", $i
    For $i = 1 To $n
        $s &= $sChar
    Next
    Return $s
EndFunc

Func _GetFileName($sPath)
    Local $aPath = StringSplit($sPath, "\")
    Return $aPath[$aPath[0]]
EndFunc

Func _SetStatus($sMsg)
    GUICtrlSetData($g_hLblStatus, "  " & $sMsg)
EndFunc
