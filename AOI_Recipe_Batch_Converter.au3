; ============================================================
;  AOI Recipe Batch Converter - AutoIt3
;  自動掃描當前資料夾，將所有 .RCP 轉換為 TXT
;  解析二進位 RCP 格式，產生可讀文字報告
; ============================================================
#NoTrayIcon
#include <File.au3>
#include <Array.au3>

; 二進位常數
Global Const $RECORD_SIZE   = 428
Global Const $RECORD_START  = 0x811C
Global Const $HEADER_BASE   = 0x7F6C

; 全域變數
Global $g_iTotal         = 0
Global $g_iBoardX        = 0
Global $g_iBoardY        = 0
Global $g_hRawBuf        = ""

; ============================================================
;  主程式
; ============================================================
_Main()

; ============================================================
Func _Main()
    Local $sScriptDir = @ScriptDir
    Local $aFiles
    Local $i
    Local $iSuccess = 0, $iFail = 0
    
    ConsoleWrite("AOI Recipe Batch Converter" & @CRLF)
    ConsoleWrite("=" & _StrRep("=", 50) & @CRLF)
    ConsoleWrite("掃描資料夾: " & $sScriptDir & @CRLF & @CRLF)
    
    ; 取得所有 .RCP 檔案
    $aFiles = _FileListToArray($sScriptDir, "*.RCP", $FLTA_FILES, False)
    If @error Or Not IsArray($aFiles) Then
        ConsoleWrite("找不到 .RCP 檔案" & @CRLF)
        Sleep(3000)
        Exit 1
    EndIf
    
    ConsoleWrite("找到 " & $aFiles[0] & " 個 RCP 檔案" & @CRLF & @CRLF)
    
    ; 逐一轉換
    For $i = 1 To $aFiles[0]
        Local $sRcpFile = $sScriptDir & "\" & $aFiles[$i]
        Local $sTxtFile = StringLeft($sRcpFile, StringInStr($sRcpFile, ".", 0, -1) - 1) & ".txt"
        
        ConsoleWrite("[" & $i & "/" & $aFiles[0] & "] " & $aFiles[$i] & " ... ")
        
        If _ConvertRcpToTxt($sRcpFile, $sTxtFile) Then
            ConsoleWrite("成功" & @CRLF)
            $iSuccess += 1
        Else
            ConsoleWrite("失敗" & @CRLF)
            $iFail += 1
        EndIf
    Next
    
    ; 完成報告
    ConsoleWrite(@CRLF & "=" & _StrRep("=", 50) & @CRLF)
    ConsoleWrite("完成: 成功 " & $iSuccess & " 個，失敗 " & $iFail & " 個" & @CRLF)
    Sleep(2000)
EndFunc

; ============================================================
;  轉換單一 RCP 為 TXT
; ============================================================
Func _ConvertRcpToTxt($sRcpFile, $sTxtFile)
    Local $hFile, $buffer, $i, $base
    Local $aRecords[842][18]   ; 最多 842 筆
    
    ; 開啟 RCP 檔案
    $hFile = FileOpen($sRcpFile, 16)   ; 16 = 二進位
    If $hFile = -1 Then Return False
    
    ; 讀取整個檔案
    FileSetPos($hFile, 0, 0)
    $g_hRawBuf = FileRead($hFile)
    
    ; 讀取 Header
    $g_iTotal  = _ReadInt32($hFile, $HEADER_BASE + 0)
    $g_iBoardX = _ReadInt32($hFile, $HEADER_BASE + 24)
    $g_iBoardY = _ReadInt32($hFile, $HEADER_BASE + 28)
    
    ; 驗證
    If $g_iTotal <= 0 Or $g_iTotal > 1000 Then
        FileClose($hFile)
        Return False
    EndIf
    
    ; 讀取所有記錄
    For $i = 0 To $g_iTotal - 1
        $base = $RECORD_START + $i * $RECORD_SIZE
        $aRecords[$i][0]  = $i + 1                                    ; Seq
        $aRecords[$i][1]  = _ReadInt32($hFile, $base + 12)            ; ID
        $aRecords[$i][2]  = _ReadInt32($hFile, $base + 16)            ; X
        $aRecords[$i][3]  = _ReadInt32($hFile, $base + 20)            ; Y
        $aRecords[$i][4]  = _ReadInt32($hFile, $base + 24)            ; W
        $aRecords[$i][5]  = _ReadInt32($hFile, $base + 28)            ; H
        $aRecords[$i][6]  = _ReadInt32($hFile, $base + 64)            ; Algo
        $aRecords[$i][7]  = _ReadInt32($hFile, $base + 72)            ; ThreshHi
        $aRecords[$i][8]  = _ReadInt32($hFile, $base + 76)            ; ThreshLo
        $aRecords[$i][9]  = _ReadInt32($hFile, $base + 80)            ; Brightness
        $aRecords[$i][10] = _ReadInt32($hFile, $base + 84)            ; P1
        $aRecords[$i][11] = _ReadInt32($hFile, $base + 88)            ; P2
        $aRecords[$i][12] = _ReadInt32($hFile, $base + 92)            ; R_min
        $aRecords[$i][13] = _ReadInt32($hFile, $base + 96)            ; G_min
        $aRecords[$i][14] = _ReadInt32($hFile, $base + 100)           ; B_min
        $aRecords[$i][15] = _ReadInt32($hFile, $base + 108)           ; R_max
        $aRecords[$i][16] = _ReadInt32($hFile, $base + 112)           ; G_max
        $aRecords[$i][17] = _ReadInt32($hFile, $base + 116)           ; B_max
    Next
    
    FileClose($hFile)
    
    ; 寫出 TXT 檔
    Local $hOut = FileOpen($sTxtFile, 2 + 256)   ; 2=覆寫, 256=BOM
    If $hOut = -1 Then Return False
    
    ; 檔頭
    FileWriteLine($hOut, "AOI Recipe 解析報告")
    FileWriteLine($hOut, _StrRep("=", 92))
    FileWriteLine($hOut, "檔案名稱 : " & _GetFileName($sRcpFile))
    FileWriteLine($hOut, "元件總數 : " & $g_iTotal)
    FileWriteLine($hOut, "板面尺寸 : X=" & $g_iBoardX & " um (" & _FmtMM($g_iBoardX) & " mm)  Y=" & _
                          $g_iBoardY & " um (" & _FmtMM($g_iBoardY) & " mm)")
    FileWriteLine($hOut, "產生時間 : " & @YEAR & "/" & @MON & "/" & @MDAY & " " & @HOUR & ":" & @MIN & ":" & @SEC)
    FileWriteLine($hOut, "")
    FileWriteLine($hOut, _StrRep("-", 92))
    
    ; 欄位標題
    Local $sHdr = _RPad("  #", 5) & _RPad("X(um)", 9) & _RPad("Y(um)", 9) & _
                  _RPad("W(um)", 8) & _RPad("H(um)", 8) & _RPad("Algo", 7) & _
                  _RPad("Bright", 8) & _RPad("ThrHi", 8) & _RPad("ThrLo", 8) & _
                  _RPad("P1", 7) & _RPad("P2", 7) & _RPad("Rmin", 6) & _
                  _RPad("Gmin", 6) & _RPad("Bmin", 6) & _RPad("Rmax", 6) & _
                  _RPad("Gmax", 6) & _RPad("Bmax", 6)
    FileWriteLine($hOut, $sHdr)
    FileWriteLine($hOut, _StrRep("-", 92))
    
    ; 資料列
    For $i = 0 To $g_iTotal - 1
        Local $sRow = _RPad($aRecords[$i][0], 5) & _
                      _RPad($aRecords[$i][2], 9) & _RPad($aRecords[$i][3], 9) & _
                      _RPad($aRecords[$i][4], 8) & _RPad($aRecords[$i][5], 8) & _
                      _RPad($aRecords[$i][6], 7) & _RPad($aRecords[$i][9], 8) & _
                      _RPad($aRecords[$i][7], 8) & _RPad($aRecords[$i][8], 8) & _
                      _RPad($aRecords[$i][10], 7) & _RPad($aRecords[$i][11], 7) & _
                      _RPad($aRecords[$i][12], 6) & _RPad($aRecords[$i][13], 6) & _
                      _RPad($aRecords[$i][14], 6) & _RPad($aRecords[$i][15], 6) & _
                      _RPad($aRecords[$i][16], 6) & _RPad($aRecords[$i][17], 6)
        FileWriteLine($hOut, $sRow)
    Next
    
    FileWriteLine($hOut, "")
    FileWriteLine($hOut, "共 " & $g_iTotal & " 筆元件記錄")
    
    FileClose($hOut)
    Return True
EndFunc

; ============================================================
;  讀取 Int32 (Little-Endian)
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
;  輔助函式
; ============================================================

; 靠左補空白（固定寬度）
Func _RPad($v, $n)
    Local $s = String($v)
    If StringLen($s) >= $n Then Return StringLeft($s, $n)
    Return $s & _StrRep(" ", $n - StringLen($s))
EndFunc

; 格式化 um → mm
Func _FmtMM($um)
    Local $neg = ""
    If $um < 0 Then
        $neg = "-"
        $um = -$um
    EndIf
    Return $neg & Int($um / 1000) & "." & StringRight("000" & Mod($um, 1000), 3)
EndFunc

; 重複字元 n 次
Func _StrRep($sChar, $n)
    Local $s = "", $i
    For $i = 1 To $n
        $s &= $sChar
    Next
    Return $s
EndFunc

; 取得檔名
Func _GetFileName($sPath)
    Local $aPath = StringSplit($sPath, "\")
    Return $aPath[$aPath[0]]
EndFunc
