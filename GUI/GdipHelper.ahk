#Requires AutoHotkey v2.0

class GdipHelper {
    static pToken := 0

    static Startup() {
        if (this.pToken != 0)
            return this.pToken
        si := Buffer(A_PtrSize = 8 ? 24 : 16, 0)
        NumPut("UInt", 1, si, 0) ; GdiplusVersion = 1
        pToken := 0
        DllCall("gdiplus\GdiplusStartup", "Ptr*", &pToken, "Ptr", si.Ptr, "Ptr", 0)
        this.pToken := pToken
        return pToken
    }

    static Shutdown() {
        if (this.pToken != 0) {
            DllCall("gdiplus\GdiplusShutdown", "Ptr", this.pToken)
            this.pToken := 0
        }
    }

    static CreateDIBSection(w, h, &hBitmap, &hdc, &obm) {
        hdcScreen := DllCall("user32\GetDC", "Ptr", 0, "Ptr")
        hdc := DllCall("gdi32\CreateCompatibleDC", "Ptr", hdcScreen, "Ptr")
        DllCall("user32\ReleaseDC", "Ptr", 0, "Ptr", hdcScreen)

        bi := Buffer(40, 0)
        NumPut("UInt", 40, bi, 0)        ; biSize
        NumPut("Int", w, bi, 4)          ; biWidth
        NumPut("Int", -h, bi, 8)         ; biHeight (top-down)
        NumPut("UShort", 1, bi, 12)      ; biPlanes
        NumPut("UShort", 32, bi, 14)     ; biBitCount = 32 ARGB
        NumPut("UInt", 0, bi, 16)        ; biCompression = BI_RGB

        ppvBits := 0
        hBitmap := DllCall("gdi32\CreateDIBSection", "Ptr", hdc, "Ptr", bi.Ptr, "UInt", 0, "Ptr*", &ppvBits, "Ptr", 0, "UInt", 0, "Ptr")
        obm := DllCall("gdi32\SelectObject", "Ptr", hdc, "Ptr", hBitmap, "Ptr")
    }

    static GraphicsFromHDC(hdc) {
        pGraphics := 0
        DllCall("gdiplus\GdipCreateFromHDC", "Ptr", hdc, "Ptr*", &pGraphics)
        ; SmoothingModeAntiAlias = 4
        DllCall("gdiplus\GdipSetSmoothingMode", "Ptr", pGraphics, "Int", 4)
        ; TextRenderingHintClearTypeGridFit = 5 or AntiAlias = 4
        DllCall("gdiplus\GdipSetTextRenderingHint", "Ptr", pGraphics, "Int", 4)
        return pGraphics
    }

    static DeleteGraphics(pGraphics) {
        if (pGraphics != 0)
            DllCall("gdiplus\GdipDeleteGraphics", "Ptr", pGraphics)
    }

    static GraphicsClear(pGraphics, argbColor := 0x00000000) {
        DllCall("gdiplus\GdipGraphicsClear", "Ptr", pGraphics, "UInt", argbColor)
    }

    static CreateSolidBrush(argbColor) {
        pBrush := 0
        DllCall("gdiplus\GdipCreateSolidFill", "UInt", argbColor, "Ptr*", &pBrush)
        return pBrush
    }

    static DeleteBrush(pBrush) {
        if (pBrush != 0)
            DllCall("gdiplus\GdipDeleteBrush", "Ptr", pBrush)
    }

    static CreatePen(argbColor, width) {
        pPen := 0
        DllCall("gdiplus\GdipCreatePen1", "UInt", argbColor, "Float", width, "Int", 2, "Ptr*", &pPen)
        return pPen
    }

    static DeletePen(pPen) {
        if (pPen != 0)
            DllCall("gdiplus\GdipDeletePen", "Ptr", pPen)
    }

    static FillPie(pGraphics, pBrush, x, y, w, h, startAngle, sweepAngle) {
        DllCall("gdiplus\GdipFillPie", "Ptr", pGraphics, "Ptr", pBrush, "Float", x, "Float", y, "Float", w, "Float", h, "Float", startAngle, "Float", sweepAngle)
    }

    static DrawPie(pGraphics, pPen, x, y, w, h, startAngle, sweepAngle) {
        DllCall("gdiplus\GdipDrawPie", "Ptr", pGraphics, "Ptr", pPen, "Float", x, "Float", y, "Float", w, "Float", h, "Float", startAngle, "Float", sweepAngle)
    }

    static FillEllipse(pGraphics, pBrush, x, y, w, h) {
        DllCall("gdiplus\GdipFillEllipse", "Ptr", pGraphics, "Ptr", pBrush, "Float", x, "Float", y, "Float", w, "Float", h)
    }

    static DrawEllipse(pGraphics, pPen, x, y, w, h) {
        DllCall("gdiplus\GdipDrawEllipse", "Ptr", pGraphics, "Ptr", pPen, "Float", x, "Float", y, "Float", w, "Float", h)
    }

    static DrawLine(pGraphics, pPen, x1, y1, x2, y2) {
        DllCall("gdiplus\GdipDrawLine", "Ptr", pGraphics, "Ptr", pPen, "Float", x1, "Float", y1, "Float", x2, "Float", y2)
    }

    static LoadBitmap(filePath) {
        pBitmap := 0
        DllCall("gdiplus\GdipCreateBitmapFromFile", "Str", filePath, "Ptr*", &pBitmap)
        return pBitmap
    }

    static DisposeImage(pImage) {
        if (pImage != 0)
            DllCall("gdiplus\GdipDisposeImage", "Ptr", pImage)
    }

    static DrawImage(pGraphics, pImage, x, y, w, h) {
        DllCall("gdiplus\GdipDrawImageRectRect", "Ptr", pGraphics, "Ptr", pImage
            , "Float", x, "Float", y, "Float", w, "Float", h
            , "Float", 0, "Float", 0, "Float", w, "Float", h
            , "Int", 2, "Ptr", 0, "Ptr", 0, "Ptr", 0)
    }

    static DrawImageSource(pGraphics, pImage, dx, dy, dw, dh, sx, sy, sw, sh) {
        DllCall("gdiplus\GdipDrawImageRectRect", "Ptr", pGraphics, "Ptr", pImage
            , "Float", dx, "Float", dy, "Float", dw, "Float", dh
            , "Float", sx, "Float", sy, "Float", sw, "Float", sh
            , "Int", 2, "Ptr", 0, "Ptr", 0, "Ptr", 0)
    }

    static DrawString(pGraphics, text, fontName, fontSize, isBold, argbColor, x, y, w, h, align := 1) {
        ; Create Font Family
        pFontFamily := 0
        DllCall("gdiplus\GdipCreateFontFamilyFromName", "Str", fontName, "Ptr", 0, "Ptr*", &pFontFamily)
        if (!pFontFamily)
            DllCall("gdiplus\GdipCreateFontFamilyFromName", "Str", "Segoe UI", "Ptr", 0, "Ptr*", &pFontFamily)

        ; Style: 0 = Regular, 1 = Bold
        style := isBold ? 1 : 0
        pFont := 0
        DllCall("gdiplus\GdipCreateFont", "Ptr", pFontFamily, "Float", fontSize, "Int", style, "Int", 0, "Ptr*", &pFont)

        ; StringFormat
        pFormat := 0
        DllCall("gdiplus\GdipCreateStringFormat", "Int", 0, "Int", 0, "Ptr*", &pFormat)
        ; Alignment: 0 = Near (Left), 1 = Center, 2 = Far (Right)
        DllCall("gdiplus\GdipSetStringFormatAlign", "Ptr", pFormat, "Int", align)
        ; Line Alignment: 1 = Center vertically
        DllCall("gdiplus\GdipSetStringFormatLineAlign", "Ptr", pFormat, "Int", 1)

        ; RectF
        rectF := Buffer(16, 0)
        NumPut("Float", x, rectF, 0)
        NumPut("Float", y, rectF, 4)
        NumPut("Float", w, rectF, 8)
        NumPut("Float", h, rectF, 12)

        pBrush := this.CreateSolidBrush(argbColor)

        DllCall("gdiplus\GdipDrawString", "Ptr", pGraphics, "Str", text, "Int", -1, "Ptr", pFont, "Ptr", rectF.Ptr, "Ptr", pFormat, "Ptr", pBrush)

        this.DeleteBrush(pBrush)
        DllCall("gdiplus\GdipDeleteStringFormat", "Ptr", pFormat)
        DllCall("gdiplus\GdipDeleteFont", "Ptr", pFont)
        DllCall("gdiplus\GdipDeleteFontFamily", "Ptr", pFontFamily)
    }

    static UpdateLayeredWindow(hwnd, hdc, x, y, w, h, alpha := 255) {
        ptDst := Buffer(8, 0)
        NumPut("Int", x, ptDst, 0)
        NumPut("Int", y, ptDst, 4)

        size := Buffer(8, 0)
        NumPut("Int", w, size, 0)
        NumPut("Int", h, size, 4)

        ptSrc := Buffer(8, 0)
        NumPut("Int", 0, ptSrc, 0)
        NumPut("Int", 0, ptSrc, 4)

        blend := Buffer(4, 0)
        NumPut("UChar", 0, blend, 0)      ; AC_SRC_OVER
        NumPut("UChar", 0, blend, 1)      ; BlendFlags
        NumPut("UChar", alpha, blend, 2)  ; SourceConstantAlpha
        NumPut("UChar", 1, blend, 3)      ; AC_SRC_ALPHA (use per-pixel alpha channel!)

        ; ULW_ALPHA = 0x00000002
        return DllCall("user32\UpdateLayeredWindow"
            , "Ptr", hwnd
            , "Ptr", 0
            , "Ptr", ptDst.Ptr
            , "Ptr", size.Ptr
            , "Ptr", hdc
            , "Ptr", ptSrc.Ptr
            , "UInt", 0
            , "Ptr", blend.Ptr
            , "UInt", 0x00000002)
    }
}
