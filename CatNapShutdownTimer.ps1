#requires -Version 5.1

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

if (-not ('CatNapClay.ClayPanel' -as [type])) {
    Add-Type -ReferencedAssemblies @('System.Windows.Forms', 'System.Drawing') -TypeDefinition @'
using System;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Runtime.InteropServices;
using System.Windows.Forms;

namespace CatNapClay
{
    public static class ClayRenderer
    {
        public static Color Blend(Color a, Color b, float amount)
        {
            float t = Math.Max(0f, Math.Min(1f, amount));
            int r = (int)Math.Round(a.R + (b.R - a.R) * t);
            int g = (int)Math.Round(a.G + (b.G - a.G) * t);
            int bl = (int)Math.Round(a.B + (b.B - a.B) * t);
            return Color.FromArgb(a.A, r, g, bl);
        }

        public static GraphicsPath CreateRoundedPath(RectangleF rect, float radius)
        {
            GraphicsPath path = new GraphicsPath();
            if (rect.Width <= 0f || rect.Height <= 0f)
            {
                return path;
            }

            float r = Math.Max(0f, Math.Min(radius, Math.Min(rect.Width, rect.Height) / 2f));
            if (r <= 0.5f)
            {
                path.AddRectangle(rect);
                path.CloseFigure();
                return path;
            }

            float d = r * 2f;
            path.AddArc(rect.X, rect.Y, d, d, 180f, 90f);
            path.AddArc(rect.Right - d, rect.Y, d, d, 270f, 90f);
            path.AddArc(rect.Right - d, rect.Bottom - d, d, d, 0f, 90f);
            path.AddArc(rect.X, rect.Bottom - d, d, d, 90f, 90f);
            path.CloseFigure();
            return path;
        }

        public static RectangleF GetBodyRect(Rectangle clientRect, int shadowPadding, bool inset, bool pressed)
        {
            if (inset)
            {
                float pad = Math.Max(1f, shadowPadding);
                return new RectangleF(
                    clientRect.X + pad,
                    clientRect.Y + pad,
                    Math.Max(1f, clientRect.Width - pad * 2f - 1f),
                    Math.Max(1f, clientRect.Height - pad * 2f - 1f)
                );
            }

            float sidePad = Math.Max(2f, shadowPadding);
            float topPad = Math.Max(2f, shadowPadding - 3f);
            float bottomPad = Math.Max(3f, shadowPadding + 2f);
            float pressShift = pressed ? 1.5f : 0f;

            return new RectangleF(
                clientRect.X + sidePad,
                clientRect.Y + topPad + pressShift,
                Math.Max(1f, clientRect.Width - sidePad * 2f - 1f),
                Math.Max(1f, clientRect.Height - topPad - bottomPad - 1f)
            );
        }

        public static void DrawSurface(
            Graphics g,
            Rectangle clientRect,
            float cornerRadius,
            Color fillColor,
            Color shadowColor,
            Color innerShadowColor,
            Color highlightColor,
            int shadowPadding,
            bool inset,
            bool drawShadow,
            bool pressed)
        {
            g.SmoothingMode = SmoothingMode.AntiAlias;
            g.PixelOffsetMode = PixelOffsetMode.HighQuality;
            g.CompositingQuality = CompositingQuality.HighQuality;

            RectangleF bodyRect = GetBodyRect(clientRect, shadowPadding, inset, pressed);
            if (bodyRect.Width <= 2f || bodyRect.Height <= 2f)
            {
                return;
            }

            if (inset)
            {
                using (GraphicsPath bodyPath = CreateRoundedPath(bodyRect, cornerRadius))
                {
                    using (SolidBrush fillBrush = new SolidBrush(fillColor))
                    {
                        g.FillPath(fillBrush, bodyPath);
                    }

                    GraphicsState state = g.Save();
                    g.SetClip(bodyPath);

                    float[] shadowWidths = new float[] { 7f, 4f, 1.8f };
                    int[] shadowAlphas = new int[] { 24, 34, 48 };
                    for (int i = 0; i < shadowWidths.Length; i++)
                    {
                        using (LinearGradientBrush rimBrush = new LinearGradientBrush(
                            bodyRect,
                            Color.FromArgb(shadowAlphas[i], innerShadowColor),
                            Color.FromArgb(0, innerShadowColor),
                            132f))
                        using (Pen rimPen = new Pen(rimBrush, shadowWidths[i]))
                        {
                            rimPen.LineJoin = LineJoin.Round;
                            g.DrawPath(rimPen, bodyPath);
                        }
                    }

                    using (LinearGradientBrush hiBrush = new LinearGradientBrush(
                        bodyRect,
                        Color.FromArgb(0, highlightColor),
                        Color.FromArgb(165, highlightColor),
                        132f))
                    using (Pen hiPen = new Pen(hiBrush, 2.6f))
                    {
                        hiPen.LineJoin = LineJoin.Round;
                        g.DrawPath(hiPen, bodyPath);
                    }

                    g.Restore(state);

                    using (Pen edgePen = new Pen(Color.FromArgb(52, innerShadowColor), 1f))
                    {
                        g.DrawPath(edgePen, bodyPath);
                    }
                }
                return;
            }

            if (drawShadow && shadowPadding > 0)
            {
                int layers = Math.Min(6, Math.Max(3, shadowPadding - 1));
                float baseDy = pressed ? 1.5f : 3.2f;
                float baseDx = pressed ? 0.5f : 1.0f;

                for (int i = layers; i >= 1; i--)
                {
                    float spread = (i - 1) * 0.95f;
                    float dy = baseDy + i * (pressed ? 0.45f : 0.78f);
                    float dx = baseDx + i * 0.22f;
                    RectangleF sRect = new RectangleF(
                        bodyRect.X - spread * 0.55f + dx,
                        bodyRect.Y - spread * 0.25f + dy,
                        bodyRect.Width + spread * 1.1f,
                        bodyRect.Height + spread * 0.95f
                    );

                    int alpha = Math.Max(4, (int)Math.Round((layers - i + 1) * (pressed ? 3.2 : 5.2)));
                    using (GraphicsPath sPath = CreateRoundedPath(sRect, cornerRadius + spread * 0.4f))
                    using (SolidBrush sBrush = new SolidBrush(Color.FromArgb(alpha, shadowColor)))
                    {
                        g.FillPath(sBrush, sPath);
                    }
                }
            }

            using (GraphicsPath bodyPath = CreateRoundedPath(bodyRect, cornerRadius))
            {
                float topBlend = (cornerRadius >= 24f && !pressed) ? 0.0f : (pressed ? 0.04f : 0.08f);
                float botBlend = (cornerRadius >= 24f && !pressed) ? 0.0f : (pressed ? 0.12f : 0.04f);
                Color topLight = Blend(fillColor, highlightColor, topBlend);
                Color bottomShade = Blend(fillColor, innerShadowColor, botBlend);
                using (LinearGradientBrush bodyBrush = new LinearGradientBrush(bodyRect, topLight, bottomShade, 128f))
                {
                    g.FillPath(bodyBrush, bodyPath);
                }

                GraphicsState state = g.Save();
                g.SetClip(bodyPath);

                float[] cushionWidths = new float[] { 9f, 5f, 2.2f };
                int[] cushionAlphas = pressed ? new int[] { 24, 34, 48 } : new int[] { 28, 42, 62 };
                for (int i = 0; i < cushionWidths.Length; i++)
                {
                    using (LinearGradientBrush cBrush = new LinearGradientBrush(
                        bodyRect,
                        Color.FromArgb(0, innerShadowColor),
                        Color.FromArgb(cushionAlphas[i], innerShadowColor),
                        132f))
                    {
                        cBrush.SetBlendTriangularShape(1f, 0.55f);
                        using (Pen cPen = new Pen(cBrush, cushionWidths[i]))
                        {
                            cPen.LineJoin = LineJoin.Round;
                            g.DrawPath(cPen, bodyPath);
                        }
                    }
                }

                float[] specWidths = new float[] { 6.5f, 3.2f, 1.4f };
                int[] specAlphas = pressed ? new int[] { 35, 65, 110 } : new int[] { 55, 105, 175 };
                for (int i = 0; i < specWidths.Length; i++)
                {
                    using (LinearGradientBrush hBrush = new LinearGradientBrush(
                        bodyRect,
                        Color.FromArgb(specAlphas[i], highlightColor),
                        Color.FromArgb(0, highlightColor),
                        132f))
                    using (Pen hPen = new Pen(hBrush, specWidths[i]))
                    {
                        hPen.LineJoin = LineJoin.Round;
                        g.DrawPath(hPen, bodyPath);
                    }
                }

                g.Restore(state);

                using (LinearGradientBrush borderBrush = new LinearGradientBrush(
                    bodyRect,
                    Color.FromArgb(120, highlightColor),
                    Color.FromArgb(55, innerShadowColor),
                    132f))
                using (Pen borderPen = new Pen(borderBrush, 1f))
                {
                    g.DrawPath(borderPen, bodyPath);
                }
            }
        }
    }

    public class ClayPanel : Panel
    {
        public float CornerRadius { get; set; }
        public Color FillColor { get; set; }
        public Color OuterBackColor { get; set; }
        public Color ShadowColor { get; set; }
        public Color InnerShadowColor { get; set; }
        public Color HighlightColor { get; set; }
        public int ShadowPadding { get; set; }
        public bool Inset { get; set; }
        public bool DrawShadow { get; set; }

        public ClayPanel()
        {
            SetStyle(
                ControlStyles.AllPaintingInWmPaint |
                ControlStyles.UserPaint |
                ControlStyles.OptimizedDoubleBuffer |
                ControlStyles.ResizeRedraw,
                true
            );
            OuterBackColor = Color.FromArgb(255, 243, 236, 230);
            BackColor = Color.FromArgb(255, 252, 249, 246);
            CornerRadius = 24f;
            FillColor = Color.FromArgb(255, 252, 249, 246);
            ShadowColor = Color.FromArgb(255, 176, 150, 136);
            InnerShadowColor = Color.FromArgb(255, 206, 184, 172);
            HighlightColor = Color.White;
            ShadowPadding = 8;
            Inset = false;
            DrawShadow = true;
        }

        protected override void OnPaintBackground(PaintEventArgs e)
        {
        }

        protected override void OnPaint(PaintEventArgs e)
        {
            using (SolidBrush outerBrush = new SolidBrush(OuterBackColor))
            {
                e.Graphics.FillRectangle(outerBrush, ClientRectangle);
            }
            ClayRenderer.DrawSurface(
                e.Graphics,
                ClientRectangle,
                CornerRadius,
                FillColor,
                ShadowColor,
                InnerShadowColor,
                HighlightColor,
                ShadowPadding,
                Inset,
                DrawShadow,
                false
            );
            base.OnPaint(e);
        }
    }

    public class ClayButton : Button
    {
        private bool _isHovered;
        private bool _isPressed;

        public float CornerRadius { get; set; }
        public Color FillColor { get; set; }
        public Color OuterBackColor { get; set; }
        public Color HoverColor { get; set; }
        public Color PressedColor { get; set; }
        public Color ShadowColor { get; set; }
        public Color InnerShadowColor { get; set; }
        public Color HighlightColor { get; set; }
        public int ShadowPadding { get; set; }
        public bool DrawShadow { get; set; }
        public bool IsFlatBlend { get; set; }

        public ClayButton()
        {
            SetStyle(
                ControlStyles.AllPaintingInWmPaint |
                ControlStyles.UserPaint |
                ControlStyles.OptimizedDoubleBuffer |
                ControlStyles.ResizeRedraw,
                true
            );
            OuterBackColor = Color.FromArgb(255, 252, 249, 246);
            BackColor = Color.FromArgb(255, 252, 249, 246);
            FlatStyle = FlatStyle.Flat;
            FlatAppearance.BorderSize = 0;
            Cursor = Cursors.Hand;
            CornerRadius = 16f;
            FillColor = Color.FromArgb(255, 71, 145, 149);
            HoverColor = Color.FromArgb(255, 61, 130, 134);
            PressedColor = Color.FromArgb(255, 53, 117, 121);
            ShadowColor = Color.FromArgb(255, 64, 132, 136);
            InnerShadowColor = Color.FromArgb(255, 36, 92, 96);
            HighlightColor = Color.White;
            ShadowPadding = 5;
            DrawShadow = true;
            IsFlatBlend = false;
        }

        protected override void OnPaintBackground(PaintEventArgs pevent)
        {
        }

        protected override void OnMouseEnter(EventArgs e)
        {
            _isHovered = true;
            Invalidate();
            base.OnMouseEnter(e);
        }

        protected override void OnMouseLeave(EventArgs e)
        {
            _isHovered = false;
            _isPressed = false;
            Invalidate();
            base.OnMouseLeave(e);
        }

        protected override void OnMouseDown(MouseEventArgs mevent)
        {
            if (mevent.Button == MouseButtons.Left)
            {
                _isPressed = true;
                Invalidate();
            }
            base.OnMouseDown(mevent);
        }

        protected override void OnMouseUp(MouseEventArgs mevent)
        {
            _isPressed = false;
            Invalidate();
            base.OnMouseUp(mevent);
        }

        protected override void OnGotFocus(EventArgs e)
        {
            Invalidate();
            base.OnGotFocus(e);
        }

        protected override void OnLostFocus(EventArgs e)
        {
            Invalidate();
            base.OnLostFocus(e);
        }

        protected override void OnEnabledChanged(EventArgs e)
        {
            if (!Enabled)
            {
                _isHovered = false;
                _isPressed = false;
            }
            Invalidate();
            base.OnEnabledChanged(e);
        }

        protected override void OnPaint(PaintEventArgs e)
        {
            using (SolidBrush outerBrush = new SolidBrush(OuterBackColor))
            {
                e.Graphics.FillRectangle(outerBrush, ClientRectangle);
            }

            Color activeFill = FillColor;
            if (!Enabled)
            {
                activeFill = ClayRenderer.Blend(FillColor, OuterBackColor, 0.45f);
            }
            else if (_isPressed)
            {
                activeFill = PressedColor;
            }
            else if (_isHovered)
            {
                activeFill = HoverColor;
            }

            RectangleF bodyRect = ClayRenderer.GetBodyRect(ClientRectangle, ShadowPadding, false, _isPressed && Enabled);

            if (IsFlatBlend)
            {
                e.Graphics.SmoothingMode = SmoothingMode.AntiAlias;
                if (_isHovered || _isPressed)
                {
                    using (GraphicsPath hoverPath = ClayRenderer.CreateRoundedPath(bodyRect, CornerRadius))
                    using (SolidBrush hoverBrush = new SolidBrush(activeFill))
                    {
                        e.Graphics.FillPath(hoverBrush, hoverPath);
                    }
                }
            }
            else
            {
                ClayRenderer.DrawSurface(
                    e.Graphics,
                    ClientRectangle,
                    CornerRadius,
                    activeFill,
                    ShadowColor,
                    InnerShadowColor,
                    HighlightColor,
                    ShadowPadding,
                    false,
                    DrawShadow && Enabled,
                    _isPressed && Enabled
                );
            }

            if (Focused && ShowFocusCues && Enabled)
            {
                RectangleF focusRect = RectangleF.Inflate(bodyRect, -3f, -3f);
                using (GraphicsPath focusPath = ClayRenderer.CreateRoundedPath(focusRect, Math.Max(4f, CornerRadius - 3f)))
                using (Pen focusPen = new Pen(Color.FromArgb(110, ForeColor), 1.3f))
                {
                    focusPen.DashStyle = DashStyle.Dot;
                    e.Graphics.DrawPath(focusPen, focusPath);
                }
            }

            Color textColor = Enabled ? ForeColor : ClayRenderer.Blend(ForeColor, OuterBackColor, 0.45f);
            Rectangle textRect = Rectangle.Round(bodyRect);
            TextRenderer.DrawText(
                e.Graphics,
                Text,
                Font,
                textRect,
                textColor,
                TextFormatFlags.HorizontalCenter | TextFormatFlags.VerticalCenter | TextFormatFlags.SingleLine | TextFormatFlags.NoPrefix
            );
        }
    }

    public class ClayAvatar : Panel
    {
        public Image AvatarImage { get; set; }
        public Color FillColor { get; set; }
        public Color OuterBackColor { get; set; }
        public Color ShadowColor { get; set; }
        public Color InnerShadowColor { get; set; }
        public Color HighlightColor { get; set; }

        public ClayAvatar()
        {
            SetStyle(
                ControlStyles.AllPaintingInWmPaint |
                ControlStyles.UserPaint |
                ControlStyles.OptimizedDoubleBuffer |
                ControlStyles.ResizeRedraw,
                true
            );
            OuterBackColor = Color.FromArgb(255, 255, 249, 251);
            BackColor = Color.FromArgb(255, 255, 249, 251);
            FillColor = Color.FromArgb(255, 255, 244, 247);
            ShadowColor = Color.FromArgb(255, 217, 167, 184);
            InnerShadowColor = Color.FromArgb(255, 240, 198, 212);
            HighlightColor = Color.White;
        }

        protected override void OnPaintBackground(PaintEventArgs e)
        {
        }

        protected override void OnPaint(PaintEventArgs e)
        {
            using (SolidBrush outerBrush = new SolidBrush(OuterBackColor))
            {
                e.Graphics.FillRectangle(outerBrush, ClientRectangle);
            }

            RectangleF bodyRect = ClayRenderer.GetBodyRect(ClientRectangle, 7, false, false);
            float radius = Math.Min(bodyRect.Width, bodyRect.Height) / 2f;

            ClayRenderer.DrawSurface(
                e.Graphics,
                ClientRectangle,
                radius,
                FillColor,
                ShadowColor,
                InnerShadowColor,
                HighlightColor,
                7,
                false,
                true,
                false
            );

            if (AvatarImage != null)
            {
                e.Graphics.SmoothingMode = SmoothingMode.AntiAlias;
                e.Graphics.InterpolationMode = InterpolationMode.HighQualityBicubic;
                e.Graphics.PixelOffsetMode = PixelOffsetMode.HighQuality;

                float inset = 6f;
                RectangleF imgRect = new RectangleF(
                    bodyRect.X + inset,
                    bodyRect.Y + inset,
                    Math.Max(1f, bodyRect.Width - inset * 2f),
                    Math.Max(1f, bodyRect.Height - inset * 2f)
                );
                e.Graphics.DrawImage(AvatarImage, imgRect);
            }

            base.OnPaint(e);
        }
    }

    public class TwoDigitNumericUpDown : NumericUpDown
    {
        public bool WrapAround { get; set; }

        public TwoDigitNumericUpDown()
        {
            WrapAround = true;
            DecimalPlaces = 0;
            BorderStyle = BorderStyle.None;
            TextAlign = HorizontalAlignment.Center;
        }

        protected override void UpdateEditText()
        {
            Text = ((int)Value).ToString("00");
        }

        public override void UpButton()
        {
            if (WrapAround && Value >= Maximum)
            {
                Value = Minimum;
                return;
            }
            base.UpButton();
        }

        public override void DownButton()
        {
            if (WrapAround && Value <= Minimum)
            {
                Value = Maximum;
                return;
            }
            base.DownButton();
        }
    }

    public class ClayComboBox : ComboBox
    {
        public Color ArrowBackColor { get; set; }
        public Color ArrowForeColor { get; set; }

        public ClayComboBox()
        {
            ArrowBackColor = Color.White;
            ArrowForeColor = Color.FromArgb(255, 78, 53, 62);
        }

        protected override void WndProc(ref Message m)
        {
            base.WndProc(ref m);
            if (m.Msg == 0x000F)
            {
                using (Graphics g = Graphics.FromHwnd(Handle))
                {
                    g.SmoothingMode = SmoothingMode.AntiAlias;
                    int btnWidth = SystemInformation.VerticalScrollBarWidth + 4;
                    Rectangle btnRect = new Rectangle(Math.Max(0, Width - btnWidth), 0, btnWidth, Height);
                    using (SolidBrush bg = new SolidBrush(ArrowBackColor))
                    {
                        g.FillRectangle(bg, btnRect);
                    }

                    float cx = btnRect.X + btnRect.Width / 2f;
                    float cy = btnRect.Y + btnRect.Height / 2f;
                    PointF[] chevron = new PointF[]
                    {
                        new PointF(cx - 4f, cy - 2f),
                        new PointF(cx, cy + 2.5f),
                        new PointF(cx + 4f, cy - 2f)
                    };
                    using (Pen arrowPen = new Pen(ArrowForeColor, 1.7f))
                    {
                        arrowPen.StartCap = LineCap.Round;
                        arrowPen.EndCap = LineCap.Round;
                        arrowPen.LineJoin = LineJoin.Round;
                        g.DrawLines(arrowPen, chevron);
                    }
                }
            }
        }
    }

    public static class NativeTheme
    {
        [DllImport("dwmapi.dll")]
        private static extern int DwmSetWindowAttribute(IntPtr hwnd, int attr, ref int attrValue, int attrSize);

        [DllImport("uxtheme.dll", CharSet = CharSet.Unicode)]
        private static extern int SetWindowTheme(IntPtr hWnd, string pszSubAppName, string pszSubIdList);

        public static void ApplyDarkTitleBar(IntPtr hwnd, bool dark)
        {
            if (hwnd == IntPtr.Zero)
            {
                return;
            }

            int useDark = dark ? 1 : 0;
            try
            {
                if (DwmSetWindowAttribute(hwnd, 20, ref useDark, Marshal.SizeOf(typeof(int))) != 0)
                {
                    DwmSetWindowAttribute(hwnd, 19, ref useDark, Marshal.SizeOf(typeof(int)));
                }
            }
            catch
            {
            }
        }

        public static void ApplyControlTheme(Control control, bool dark)
        {
            if (control == null || !control.IsHandleCreated)
            {
                return;
            }

            string themeName = dark ? "DarkMode_Explorer" : "Explorer";
            try
            {
                SetWindowTheme(control.Handle, themeName, null);
                foreach (Control child in control.Controls)
                {
                    if (child.IsHandleCreated)
                    {
                        SetWindowTheme(child.Handle, themeName, null);
                    }
                }
            }
            catch
            {
            }
        }
    }
}
'@
}

$ErrorActionPreference = 'Stop'
if (-not [string]::IsNullOrWhiteSpace($PSScriptRoot)) {
    Import-Module (Join-Path $PSScriptRoot 'CatNapShutdownTimer.Core.psm1') -Force
}
elseif (-not (Get-Command -Name 'ConvertTo-ShutdownSeconds' -ErrorAction SilentlyContinue)) {
    throw 'Không tìm thấy module CatNapShutdownTimer.Core.psm1.'
}
[System.Windows.Forms.Application]::EnableVisualStyles()

$script:isBusy = $false
$script:pendingAction = $null
$script:pendingProcess = $null
$script:operationStopwatch = $null
$script:pendingReplacement = $false
$script:scheduleMode = 'Duration'
$script:themeMode = 'Light'
$script:statusKind = 'Idle'
$script:theme = $null
$script:requestedTargetTime = $null
$script:ownedFonts = New-Object System.Collections.Generic.List[System.Drawing.Font]
$script:catAvatarImage = $null
$script:appIcon = $null

function Get-ThemePreferencePath {
    if ([string]::IsNullOrWhiteSpace($env:LOCALAPPDATA)) {
        return $null
    }
    return (Join-Path (Join-Path $env:LOCALAPPDATA 'CatNapShutdownTimer') 'theme.txt')
}

function Get-SavedThemeMode {
    $path = Get-ThemePreferencePath
    if (-not $path -or -not (Test-Path -LiteralPath $path -PathType Leaf)) {
        return 'Light'
    }

    try {
        $raw = (Get-Content -LiteralPath $path -Raw -ErrorAction Stop).Trim()
        if ($raw -eq 'Dark') {
            return 'Dark'
        }
    }
    catch {
    }
    return 'Light'
}

function Save-ThemeMode {
    param([Parameter(Mandatory = $true)] [ValidateSet('Light', 'Dark')] [string] $Mode)

    $path = Get-ThemePreferencePath
    if (-not $path) {
        return
    }

    try {
        $dir = Split-Path -Parent $path
        if (-not (Test-Path -LiteralPath $dir -PathType Container)) {
            [void](New-Item -ItemType Directory -Path $dir -Force)
        }
        [System.IO.File]::WriteAllText($path, $Mode, [System.Text.Encoding]::UTF8)
    }
    catch {
    }
}

function New-AppFont {
    param(
        [Parameter(Mandatory = $true)] [string] $Family,
        [Parameter(Mandatory = $true)] [float] $Size,
        [Parameter(Mandatory = $true)] [System.Drawing.FontStyle] $Style
    )

    $font = New-Object System.Drawing.Font($Family, $Size, $Style)
    [void]$script:ownedFonts.Add($font)
    return $font
}

$script:themes = @{
    Light = @{
        Canvas                 = [System.Drawing.Color]::FromArgb(255, 251, 239, 243)
        Card                   = [System.Drawing.Color]::FromArgb(255, 255, 249, 251)
        CardShadow             = [System.Drawing.Color]::FromArgb(255, 212, 165, 180)
        CardInner              = [System.Drawing.Color]::FromArgb(255, 236, 200, 212)
        Highlight              = [System.Drawing.Color]::White
        AvatarFill             = [System.Drawing.Color]::FromArgb(255, 255, 244, 247)
        AvatarShadow           = [System.Drawing.Color]::FromArgb(255, 217, 167, 184)
        AvatarInner            = [System.Drawing.Color]::FromArgb(255, 240, 198, 212)
        AvatarHighlight        = [System.Drawing.Color]::White
        Track                  = [System.Drawing.Color]::FromArgb(255, 245, 226, 233)
        TrackInner             = [System.Drawing.Color]::FromArgb(255, 207, 163, 178)
        TrackHighlight         = [System.Drawing.Color]::White
        TabHover               = [System.Drawing.Color]::FromArgb(255, 251, 240, 244)
        TabPressed             = [System.Drawing.Color]::FromArgb(255, 237, 212, 222)
        Well                   = [System.Drawing.Color]::FromArgb(255, 250, 240, 244)
        WellInner              = [System.Drawing.Color]::FromArgb(255, 218, 177, 191)
        WellHighlight          = [System.Drawing.Color]::White
        InputFill              = [System.Drawing.Color]::White
        InputInner             = [System.Drawing.Color]::FromArgb(255, 222, 192, 203)
        InputHighlight         = [System.Drawing.Color]::White
        Text                   = [System.Drawing.Color]::FromArgb(255, 78, 53, 62)
        Muted                  = [System.Drawing.Color]::FromArgb(255, 143, 109, 121)
        AccentText             = [System.Drawing.Color]::FromArgb(255, 182, 78, 114)
        Primary                = [System.Drawing.Color]::FromArgb(255, 211, 107, 140)
        PrimaryHover           = [System.Drawing.Color]::FromArgb(255, 196, 90, 124)
        PrimaryPressed         = [System.Drawing.Color]::FromArgb(255, 179, 75, 109)
        PrimaryShadow          = [System.Drawing.Color]::FromArgb(255, 198, 106, 137)
        PrimaryInner           = [System.Drawing.Color]::FromArgb(255, 156, 62, 94)
        PrimaryHighlight       = [System.Drawing.Color]::FromArgb(255, 255, 236, 242)
        Chip                   = [System.Drawing.Color]::FromArgb(255, 253, 234, 240)
        ChipHover              = [System.Drawing.Color]::FromArgb(255, 250, 218, 229)
        ChipPressed            = [System.Drawing.Color]::FromArgb(255, 244, 200, 216)
        ChipShadow             = [System.Drawing.Color]::FromArgb(255, 214, 159, 178)
        ChipInner              = [System.Drawing.Color]::FromArgb(255, 234, 186, 207)
        ChipHighlight          = [System.Drawing.Color]::White
        Cancel                 = [System.Drawing.Color]::FromArgb(255, 248, 229, 235)
        CancelHover            = [System.Drawing.Color]::FromArgb(255, 242, 210, 220)
        CancelPressed          = [System.Drawing.Color]::FromArgb(255, 233, 191, 203)
        CancelShadow           = [System.Drawing.Color]::FromArgb(255, 206, 152, 168)
        CancelInner            = [System.Drawing.Color]::FromArgb(255, 226, 178, 193)
        CancelHighlight        = [System.Drawing.Color]::White
        ThemeBtn               = [System.Drawing.Color]::FromArgb(255, 249, 232, 238)
        ThemeBtnHover          = [System.Drawing.Color]::FromArgb(255, 244, 217, 227)
        ThemeBtnPressed        = [System.Drawing.Color]::FromArgb(255, 235, 199, 212)
        ThemeBtnShadow         = [System.Drawing.Color]::FromArgb(255, 211, 159, 177)
        ThemeBtnInner          = [System.Drawing.Color]::FromArgb(255, 229, 183, 200)
        ThemeBtnHighlight      = [System.Drawing.Color]::White
        ThemeBtnText           = [System.Drawing.Color]::FromArgb(255, 110, 73, 87)
        StatusIdleBg           = [System.Drawing.Color]::FromArgb(255, 250, 240, 244)
        StatusIdleInner        = [System.Drawing.Color]::FromArgb(255, 223, 186, 199)
        StatusBadgeIdle        = [System.Drawing.Color]::White
        StatusOkBg             = [System.Drawing.Color]::FromArgb(255, 235, 247, 241)
        StatusOkInner          = [System.Drawing.Color]::FromArgb(255, 179, 217, 197)
        StatusBadgeOk          = [System.Drawing.Color]::White
        StatusErrBg            = [System.Drawing.Color]::FromArgb(255, 253, 236, 239)
        StatusErrInner         = [System.Drawing.Color]::FromArgb(255, 228, 178, 188)
        StatusBadgeErr         = [System.Drawing.Color]::White
        BadgeTodayBg           = [System.Drawing.Color]::FromArgb(255, 253, 236, 242)
        BadgeTodayInner        = [System.Drawing.Color]::FromArgb(255, 228, 182, 198)
        BadgeTodayHighlight    = [System.Drawing.Color]::White
        BadgeTomorrowBg        = [System.Drawing.Color]::FromArgb(255, 255, 240, 226)
        BadgeTomorrowInner     = [System.Drawing.Color]::FromArgb(255, 230, 195, 164)
        BadgeTomorrowHighlight = [System.Drawing.Color]::White
        Success                = [System.Drawing.Color]::FromArgb(255, 43, 122, 90)
        Error                  = [System.Drawing.Color]::FromArgb(255, 182, 66, 87)
    }
    Dark = @{
        Canvas                 = [System.Drawing.Color]::FromArgb(255, 27, 21, 25)
        Card                   = [System.Drawing.Color]::FromArgb(255, 38, 30, 36)
        CardShadow             = [System.Drawing.Color]::FromArgb(255, 13, 9, 12)
        CardInner              = [System.Drawing.Color]::FromArgb(255, 21, 16, 20)
        Highlight              = [System.Drawing.Color]::FromArgb(255, 92, 72, 84)
        AvatarFill             = [System.Drawing.Color]::FromArgb(255, 52, 40, 48)
        AvatarShadow           = [System.Drawing.Color]::FromArgb(255, 16, 11, 14)
        AvatarInner            = [System.Drawing.Color]::FromArgb(255, 28, 21, 26)
        AvatarHighlight        = [System.Drawing.Color]::FromArgb(255, 108, 84, 99)
        Track                  = [System.Drawing.Color]::FromArgb(255, 30, 23, 28)
        TrackInner             = [System.Drawing.Color]::FromArgb(255, 15, 11, 14)
        TrackHighlight         = [System.Drawing.Color]::FromArgb(255, 74, 58, 68)
        TabHover               = [System.Drawing.Color]::FromArgb(255, 47, 37, 44)
        TabPressed             = [System.Drawing.Color]::FromArgb(255, 55, 43, 51)
        Well                   = [System.Drawing.Color]::FromArgb(255, 47, 37, 44)
        WellInner              = [System.Drawing.Color]::FromArgb(255, 27, 20, 25)
        WellHighlight          = [System.Drawing.Color]::FromArgb(255, 91, 72, 84)
        InputFill              = [System.Drawing.Color]::FromArgb(255, 58, 46, 54)
        InputInner             = [System.Drawing.Color]::FromArgb(255, 32, 24, 30)
        InputHighlight         = [System.Drawing.Color]::FromArgb(255, 106, 85, 99)
        Text                   = [System.Drawing.Color]::FromArgb(255, 247, 235, 240)
        Muted                  = [System.Drawing.Color]::FromArgb(255, 184, 158, 169)
        AccentText             = [System.Drawing.Color]::FromArgb(255, 242, 166, 192)
        Primary                = [System.Drawing.Color]::FromArgb(255, 216, 110, 145)
        PrimaryHover           = [System.Drawing.Color]::FromArgb(255, 226, 125, 158)
        PrimaryPressed         = [System.Drawing.Color]::FromArgb(255, 194, 91, 126)
        PrimaryShadow          = [System.Drawing.Color]::FromArgb(255, 18, 10, 14)
        PrimaryInner           = [System.Drawing.Color]::FromArgb(255, 146, 56, 86)
        PrimaryHighlight       = [System.Drawing.Color]::FromArgb(255, 248, 196, 214)
        Chip                   = [System.Drawing.Color]::FromArgb(255, 58, 44, 53)
        ChipHover              = [System.Drawing.Color]::FromArgb(255, 71, 54, 65)
        ChipPressed            = [System.Drawing.Color]::FromArgb(255, 48, 36, 44)
        ChipShadow             = [System.Drawing.Color]::FromArgb(255, 18, 12, 16)
        ChipInner              = [System.Drawing.Color]::FromArgb(255, 34, 24, 31)
        ChipHighlight          = [System.Drawing.Color]::FromArgb(255, 112, 87, 102)
        Cancel                 = [System.Drawing.Color]::FromArgb(255, 65, 39, 48)
        CancelHover            = [System.Drawing.Color]::FromArgb(255, 79, 48, 59)
        CancelPressed          = [System.Drawing.Color]::FromArgb(255, 54, 32, 40)
        CancelShadow           = [System.Drawing.Color]::FromArgb(255, 18, 10, 13)
        CancelInner            = [System.Drawing.Color]::FromArgb(255, 40, 22, 28)
        CancelHighlight        = [System.Drawing.Color]::FromArgb(255, 122, 77, 93)
        ThemeBtn               = [System.Drawing.Color]::FromArgb(255, 53, 40, 49)
        ThemeBtnHover          = [System.Drawing.Color]::FromArgb(255, 67, 51, 62)
        ThemeBtnPressed        = [System.Drawing.Color]::FromArgb(255, 44, 33, 41)
        ThemeBtnShadow         = [System.Drawing.Color]::FromArgb(255, 18, 12, 16)
        ThemeBtnInner          = [System.Drawing.Color]::FromArgb(255, 32, 24, 30)
        ThemeBtnHighlight      = [System.Drawing.Color]::FromArgb(255, 105, 82, 97)
        ThemeBtnText           = [System.Drawing.Color]::FromArgb(255, 245, 210, 223)
        StatusIdleBg           = [System.Drawing.Color]::FromArgb(255, 47, 36, 43)
        StatusIdleInner        = [System.Drawing.Color]::FromArgb(255, 27, 20, 25)
        StatusBadgeIdle        = [System.Drawing.Color]::FromArgb(255, 62, 48, 57)
        StatusOkBg             = [System.Drawing.Color]::FromArgb(255, 32, 51, 44)
        StatusOkInner          = [System.Drawing.Color]::FromArgb(255, 18, 32, 27)
        StatusBadgeOk          = [System.Drawing.Color]::FromArgb(255, 42, 66, 57)
        StatusErrBg            = [System.Drawing.Color]::FromArgb(255, 60, 35, 42)
        StatusErrInner         = [System.Drawing.Color]::FromArgb(255, 38, 20, 25)
        StatusBadgeErr         = [System.Drawing.Color]::FromArgb(255, 76, 45, 54)
        BadgeTodayBg           = [System.Drawing.Color]::FromArgb(255, 56, 40, 51)
        BadgeTodayInner        = [System.Drawing.Color]::FromArgb(255, 35, 24, 32)
        BadgeTodayHighlight    = [System.Drawing.Color]::FromArgb(255, 102, 77, 94)
        BadgeTomorrowBg        = [System.Drawing.Color]::FromArgb(255, 63, 46, 40)
        BadgeTomorrowInner     = [System.Drawing.Color]::FromArgb(255, 40, 28, 23)
        BadgeTomorrowHighlight = [System.Drawing.Color]::FromArgb(255, 112, 86, 74)
        Success                = [System.Drawing.Color]::FromArgb(255, 126, 217, 174)
        Error                  = [System.Drawing.Color]::FromArgb(255, 244, 143, 162)
    }
}

$script:theme = $script:themes['Light']
$cCanvas = $script:theme.Canvas
$cCard = $script:theme.Card
$cCardShadow = $script:theme.CardShadow
$cCardInner = $script:theme.CardInner
$cWell = $script:theme.Well
$cWellInner = $script:theme.WellInner
$cTrack = $script:theme.Track
$cTrackInner = $script:theme.TrackInner
$cInputFill = $script:theme.InputFill
$cInputInner = $script:theme.InputInner
$cText = $script:theme.Text
$cMuted = $script:theme.Muted
$cSuccess = $script:theme.Success
$cError = $script:theme.Error
$cAccentText = $script:theme.AccentText

$fontRegular = New-AppFont 'Segoe UI' 9.2 ([System.Drawing.FontStyle]::Regular)
$fontSmall = New-AppFont 'Segoe UI' 8.5 ([System.Drawing.FontStyle]::Regular)
$fontSmallBold = New-AppFont 'Segoe UI Semibold' 8.7 ([System.Drawing.FontStyle]::Regular)
$fontSemibold = New-AppFont 'Segoe UI Semibold' 10 ([System.Drawing.FontStyle]::Regular)
$fontInput = New-AppFont 'Segoe UI Semibold' 11.5 ([System.Drawing.FontStyle]::Regular)
$fontTitle = New-AppFont 'Segoe UI Semibold' 15.5 ([System.Drawing.FontStyle]::Regular)
$fontCat = New-AppFont 'Segoe UI Emoji' 15.5 ([System.Drawing.FontStyle]::Regular)

$form = New-Object System.Windows.Forms.Form
$form.Text = 'Hẹn Giờ Tắt Máy - Cat Sleep Timer'
$form.StartPosition = 'CenterScreen'
$form.ClientSize = New-Object System.Drawing.Size(496, 608)
$form.FormBorderStyle = 'FixedDialog'
$form.MaximizeBox = $false
$form.MinimizeBox = $true
$form.AutoScaleMode = [System.Windows.Forms.AutoScaleMode]::Dpi
$form.BackColor = $cCanvas
$form.Font = $fontRegular
$form.AccessibleName = 'Ứng dụng hẹn giờ tắt máy'

$icoPath = if (-not [string]::IsNullOrWhiteSpace($PSScriptRoot)) { Join-Path $PSScriptRoot 'assets\CatNapShutdownTimer-Cat.ico' } else { $null }
if ($icoPath -and (Test-Path -LiteralPath $icoPath -PathType Leaf)) {
    try {
        $script:appIcon = New-Object System.Drawing.Icon($icoPath)
        $form.Icon = $script:appIcon
    }
    catch {
        $script:appIcon = $null
    }
}
else {
    $entryAssembly = [System.Reflection.Assembly]::GetEntryAssembly()
    if ($entryAssembly) {
        $icoStream = $null
        try {
            $icoStream = $entryAssembly.GetManifestResourceStream('CatNapShutdownTimer.Cat.ico')
            if ($icoStream) {
                $script:appIcon = New-Object System.Drawing.Icon($icoStream)
                $form.Icon = $script:appIcon
            }
        }
        catch {
            $script:appIcon = $null
        }
        finally {
            if ($icoStream) {
                $icoStream.Dispose()
            }
        }
    }
}

$pngPath = if (-not [string]::IsNullOrWhiteSpace($PSScriptRoot)) { Join-Path $PSScriptRoot 'assets\CatNapShutdownTimer-Cat.png' } else { $null }
if ($pngPath -and (Test-Path -LiteralPath $pngPath -PathType Leaf)) {
    try {
        $script:catAvatarImage = [System.Drawing.Image]::FromFile($pngPath)
    }
    catch {
        $script:catAvatarImage = $null
    }
}
else {
    $entryAssembly = [System.Reflection.Assembly]::GetEntryAssembly()
    if ($entryAssembly) {
        $pngStream = $null
        $rawImg = $null
        try {
            $pngStream = $entryAssembly.GetManifestResourceStream('CatNapShutdownTimer.Cat.png')
            if ($pngStream) {
                $rawImg = [System.Drawing.Image]::FromStream($pngStream)
                $script:catAvatarImage = New-Object System.Drawing.Bitmap($rawImg)
            }
        }
        catch {
            $script:catAvatarImage = $null
        }
        finally {
            if ($rawImg) {
                $rawImg.Dispose()
            }
            if ($pngStream) {
                $pngStream.Dispose()
            }
        }
    }
}

$card = New-Object CatNapClay.ClayPanel
$card.Location = New-Object System.Drawing.Point(18, 14)
$card.Size = New-Object System.Drawing.Size(460, 580)
$card.CornerRadius = 28
$card.OuterBackColor = $cCanvas
$card.FillColor = $cCard
$card.BackColor = $cCard
$card.ShadowColor = $cCardShadow
$card.InnerShadowColor = $cCardInner
$card.HighlightColor = [System.Drawing.Color]::White
$card.ShadowPadding = 12
$form.Controls.Add($card)

$catAvatar = New-Object CatNapClay.ClayAvatar
$catAvatar.Location = New-Object System.Drawing.Point(190, 22)
$catAvatar.Size = New-Object System.Drawing.Size(80, 80)
$catAvatar.OuterBackColor = $cCard
$catAvatar.AvatarImage = $script:catAvatarImage
$card.Controls.Add($catAvatar)

if ($null -eq $script:catAvatarImage) {
    $catFallback = New-Object System.Windows.Forms.Label
    $catFallback.Text = '🐾'
    $catFallback.Font = $fontCat
    $catFallback.ForeColor = $cAccentText
    $catFallback.BackColor = [System.Drawing.Color]::Transparent
    $catFallback.TextAlign = 'MiddleCenter'
    $catFallback.Dock = 'Fill'
    $catAvatar.Controls.Add($catFallback)
}

$themeToggleButton = New-Object CatNapClay.ClayButton
$themeToggleButton.Text = '🌙 Tối'
$themeToggleButton.Font = $fontSmallBold
$themeToggleButton.OuterBackColor = $cCard
$themeToggleButton.CornerRadius = 15
$themeToggleButton.ShadowPadding = 4
$themeToggleButton.Location = New-Object System.Drawing.Point(340, 22)
$themeToggleButton.Size = New-Object System.Drawing.Size(92, 34)
$themeToggleButton.AccessibleName = 'Chuyển chế độ sáng tối'
$themeToggleButton.TabIndex = 10
$card.Controls.Add($themeToggleButton)

$title = New-Object System.Windows.Forms.Label
$title.Text = 'Hẹn Giờ Tắt Máy'
$title.Font = $fontTitle
$title.ForeColor = $cText
$title.BackColor = [System.Drawing.Color]::Transparent
$title.TextAlign = 'MiddleCenter'
$title.Location = New-Object System.Drawing.Point(32, 102)
$title.Size = New-Object System.Drawing.Size(396, 30)
$card.Controls.Add($title)

$subtitle = New-Object System.Windows.Forms.Label
$subtitle.Text = 'Mèo con canh giờ, bạn cứ yên tâm nghỉ ngơi nhé.'
$subtitle.Font = $fontRegular
$subtitle.ForeColor = $cMuted
$subtitle.BackColor = [System.Drawing.Color]::Transparent
$subtitle.TextAlign = 'MiddleCenter'
$subtitle.Location = New-Object System.Drawing.Point(32, 132)
$subtitle.Size = New-Object System.Drawing.Size(396, 22)
$card.Controls.Add($subtitle)

$modeTrack = New-Object CatNapClay.ClayPanel
$modeTrack.Location = New-Object System.Drawing.Point(30, 162)
$modeTrack.Size = New-Object System.Drawing.Size(400, 50)
$modeTrack.CornerRadius = 16
$modeTrack.OuterBackColor = $cCard
$modeTrack.FillColor = $cTrack
$modeTrack.BackColor = $cTrack
$modeTrack.InnerShadowColor = $cTrackInner
$modeTrack.HighlightColor = [System.Drawing.Color]::White
$modeTrack.ShadowPadding = 2
$modeTrack.Inset = $true
$modeTrack.DrawShadow = $false
$card.Controls.Add($modeTrack)

$modeDurationButton = New-Object CatNapClay.ClayButton
$modeDurationButton.Text = 'Sau khoảng thời gian'
$modeDurationButton.Font = $fontSmallBold
$modeDurationButton.OuterBackColor = $cTrack
$modeDurationButton.CornerRadius = 13
$modeDurationButton.ShadowPadding = 3
$modeDurationButton.Location = New-Object System.Drawing.Point(11, 5)
$modeDurationButton.Size = New-Object System.Drawing.Size(187, 39)
$modeDurationButton.AccessibleName = 'Chế độ hẹn sau khoảng thời gian'
$modeDurationButton.TabIndex = 0
$modeTrack.Controls.Add($modeDurationButton)

$modeClockButton = New-Object CatNapClay.ClayButton
$modeClockButton.Text = 'Vào giờ cụ thể'
$modeClockButton.Font = $fontSmallBold
$modeClockButton.OuterBackColor = $cTrack
$modeClockButton.CornerRadius = 13
$modeClockButton.ShadowPadding = 3
$modeClockButton.Location = New-Object System.Drawing.Point(202, 5)
$modeClockButton.Size = New-Object System.Drawing.Size(187, 39)
$modeClockButton.AccessibleName = 'Chế độ hẹn vào giờ cụ thể'
$modeClockButton.TabIndex = 1
$modeTrack.Controls.Add($modeClockButton)

$timePanel = New-Object CatNapClay.ClayPanel
$timePanel.Location = New-Object System.Drawing.Point(30, 220)
$timePanel.Size = New-Object System.Drawing.Size(400, 120)
$timePanel.CornerRadius = 22
$timePanel.OuterBackColor = $cCard
$timePanel.FillColor = $cWell
$timePanel.BackColor = $cWell
$timePanel.ShadowColor = $cCardShadow
$timePanel.InnerShadowColor = $cWellInner
$timePanel.HighlightColor = [System.Drawing.Color]::White
$timePanel.ShadowPadding = 6
$card.Controls.Add($timePanel)

$timeSectionLabel = New-Object System.Windows.Forms.Label
$timeSectionLabel.Text = 'Tắt máy sau khoảng thời gian'
$timeSectionLabel.Font = $fontSmallBold
$timeSectionLabel.ForeColor = $cAccentText
$timeSectionLabel.BackColor = [System.Drawing.Color]::Transparent
$timeSectionLabel.TextAlign = 'MiddleLeft'
$timeSectionLabel.Location = New-Object System.Drawing.Point(22, 12)
$timeSectionLabel.Size = New-Object System.Drawing.Size(356, 20)
$timePanel.Controls.Add($timeSectionLabel)

$numberWell = New-Object CatNapClay.ClayPanel
$numberWell.Location = New-Object System.Drawing.Point(20, 36)
$numberWell.Size = New-Object System.Drawing.Size(214, 44)
$numberWell.CornerRadius = 15
$numberWell.OuterBackColor = $cWell
$numberWell.FillColor = $cInputFill
$numberWell.BackColor = $cInputFill
$numberWell.InnerShadowColor = $cInputInner
$numberWell.HighlightColor = [System.Drawing.Color]::White
$numberWell.ShadowPadding = 2
$numberWell.Inset = $true
$numberWell.DrawShadow = $false
$timePanel.Controls.Add($numberWell)

$number = New-Object System.Windows.Forms.NumericUpDown
$number.Minimum = 1
$number.Maximum = 10080
$number.Value = 60
$number.DecimalPlaces = 0
$number.Increment = 1
$number.BorderStyle = 'None'
$number.BackColor = $cInputFill
$number.Font = $fontInput
$number.ForeColor = $cText
$number.TextAlign = 'Center'
$number.Location = New-Object System.Drawing.Point(14, 10)
$number.Size = New-Object System.Drawing.Size(186, 24)
$number.AccessibleName = 'Số lượng thời gian'
$number.TabIndex = 2
$numberWell.Controls.Add($number)

$unitWell = New-Object CatNapClay.ClayPanel
$unitWell.Location = New-Object System.Drawing.Point(244, 36)
$unitWell.Size = New-Object System.Drawing.Size(134, 44)
$unitWell.CornerRadius = 15
$unitWell.OuterBackColor = $cWell
$unitWell.FillColor = $cInputFill
$unitWell.BackColor = $cInputFill
$unitWell.InnerShadowColor = $cInputInner
$unitWell.HighlightColor = [System.Drawing.Color]::White
$unitWell.ShadowPadding = 2
$unitWell.Inset = $true
$unitWell.DrawShadow = $false
$timePanel.Controls.Add($unitWell)

$unitCrop = New-Object System.Windows.Forms.Panel
$unitCrop.Location = New-Object System.Drawing.Point(12, 8)
$unitCrop.Size = New-Object System.Drawing.Size(110, 26)
$unitCrop.BackColor = $cInputFill
$unitWell.Controls.Add($unitCrop)

$unit = New-Object CatNapClay.ClayComboBox
$unit.DropDownStyle = 'DropDownList'
$unit.FlatStyle = 'Flat'
$unit.DrawMode = [System.Windows.Forms.DrawMode]::OwnerDrawFixed
$unit.ItemHeight = 22
$unit.BackColor = $cInputFill
$unit.ArrowBackColor = $cInputFill
$unit.ArrowForeColor = $cText
$unit.Font = $fontSemibold
$unit.ForeColor = $cText
[void]$unit.Items.Add('phút')
[void]$unit.Items.Add('giờ')
$unit.SelectedIndex = 0
$unit.Location = New-Object System.Drawing.Point(-1, -1)
$unit.Size = New-Object System.Drawing.Size(112, 28)
$unit.AccessibleName = 'Đơn vị thời gian'
$unit.TabIndex = 3
$unitCrop.Controls.Add($unit)

$unit.Add_DrawItem({
    param($sender, $e)
    if ($e.Index -lt 0) {
        return
    }
    $isSelected = (($e.State -band [System.Windows.Forms.DrawItemState]::Selected) -ne 0) -and (($e.State -band [System.Windows.Forms.DrawItemState]::ComboBoxEdit) -eq 0)
    $bgColor = if ($isSelected) { $script:theme.Chip } else { $script:theme.InputFill }
    $fgColor = $script:theme.Text
    $bgBrush = New-Object System.Drawing.SolidBrush($bgColor)
    try {
        $e.Graphics.FillRectangle($bgBrush, $e.Bounds)
    }
    finally {
        $bgBrush.Dispose()
    }
    $itemText = $sender.Items[$e.Index].ToString()
    [System.Windows.Forms.TextRenderer]::DrawText(
        $e.Graphics,
        $itemText,
        $sender.Font,
        $e.Bounds,
        $fgColor,
        [System.Windows.Forms.TextFormatFlags]::Left -bor [System.Windows.Forms.TextFormatFlags]::VerticalCenter -bor [System.Windows.Forms.TextFormatFlags]::NoPrefix
    )
})

$durationPreviewLabel = New-Object System.Windows.Forms.Label
$durationPreviewLabel.Text = ''
$durationPreviewLabel.Font = $fontSmall
$durationPreviewLabel.ForeColor = $cMuted
$durationPreviewLabel.BackColor = [System.Drawing.Color]::Transparent
$durationPreviewLabel.TextAlign = 'MiddleCenter'
$durationPreviewLabel.Location = New-Object System.Drawing.Point(20, 84)
$durationPreviewLabel.Size = New-Object System.Drawing.Size(358, 22)
$durationPreviewLabel.AccessibleName = 'Thời điểm tắt máy dự kiến theo khoảng thời gian'
$timePanel.Controls.Add($durationPreviewLabel)

$timePickerWell = New-Object CatNapClay.ClayPanel
$timePickerWell.Location = New-Object System.Drawing.Point(20, 36)
$timePickerWell.Size = New-Object System.Drawing.Size(142, 44)
$timePickerWell.CornerRadius = 15
$timePickerWell.OuterBackColor = $cWell
$timePickerWell.FillColor = $cInputFill
$timePickerWell.BackColor = $cInputFill
$timePickerWell.InnerShadowColor = $cInputInner
$timePickerWell.HighlightColor = [System.Drawing.Color]::White
$timePickerWell.ShadowPadding = 2
$timePickerWell.Inset = $true
$timePickerWell.DrawShadow = $false
$timePickerWell.Visible = $false
$timePanel.Controls.Add($timePickerWell)

$defaultClockTarget = (Get-Date).AddHours(1)
$hourPicker = New-Object CatNapClay.TwoDigitNumericUpDown
$hourPicker.Minimum = 0
$hourPicker.Maximum = 23
$hourPicker.Value = $defaultClockTarget.Hour
$hourPicker.BackColor = $cInputFill
$hourPicker.ForeColor = $cText
$hourPicker.Font = $fontInput
$hourPicker.Location = New-Object System.Drawing.Point(8, 10)
$hourPicker.Size = New-Object System.Drawing.Size(54, 24)
$hourPicker.AccessibleName = 'Giờ tắt máy'
$hourPicker.TabIndex = 2
$timePickerWell.Controls.Add($hourPicker)

$clockColonLabel = New-Object System.Windows.Forms.Label
$clockColonLabel.Text = ':'
$clockColonLabel.Font = $fontInput
$clockColonLabel.ForeColor = $cText
$clockColonLabel.BackColor = $cInputFill
$clockColonLabel.TextAlign = 'MiddleCenter'
$clockColonLabel.Location = New-Object System.Drawing.Point(64, 8)
$clockColonLabel.Size = New-Object System.Drawing.Size(14, 26)
$timePickerWell.Controls.Add($clockColonLabel)

$minutePicker = New-Object CatNapClay.TwoDigitNumericUpDown
$minutePicker.Minimum = 0
$minutePicker.Maximum = 59
$minutePicker.Value = $defaultClockTarget.Minute
$minutePicker.BackColor = $cInputFill
$minutePicker.ForeColor = $cText
$minutePicker.Font = $fontInput
$minutePicker.Location = New-Object System.Drawing.Point(80, 10)
$minutePicker.Size = New-Object System.Drawing.Size(54, 24)
$minutePicker.AccessibleName = 'Phút tắt máy'
$minutePicker.TabIndex = 3
$timePickerWell.Controls.Add($minutePicker)

$clockHintCard = New-Object CatNapClay.ClayPanel
$clockHintCard.Location = New-Object System.Drawing.Point(170, 34)
$clockHintCard.Size = New-Object System.Drawing.Size(210, 48)
$clockHintCard.CornerRadius = 15
$clockHintCard.OuterBackColor = $cWell
$clockHintCard.FillColor = $script:theme.BadgeTodayBg
$clockHintCard.BackColor = $script:theme.BadgeTodayBg
$clockHintCard.InnerShadowColor = $script:theme.BadgeTodayInner
$clockHintCard.HighlightColor = $script:theme.BadgeTodayHighlight
$clockHintCard.ShadowPadding = 3
$clockHintCard.DrawShadow = $false
$clockHintCard.Visible = $false
$timePanel.Controls.Add($clockHintCard)

$clockHintLabel = New-Object System.Windows.Forms.Label
$clockHintLabel.Text = ''
$clockHintLabel.Font = $fontSmall
$clockHintLabel.ForeColor = $cText
$clockHintLabel.BackColor = [System.Drawing.Color]::Transparent
$clockHintLabel.TextAlign = 'MiddleCenter'
$clockHintLabel.Location = New-Object System.Drawing.Point(8, 5)
$clockHintLabel.Size = New-Object System.Drawing.Size(194, 36)
$clockHintLabel.AccessibleName = 'Thời điểm tắt máy dự kiến'
$clockHintCard.Controls.Add($clockHintLabel)

$clockFootnoteLabel = New-Object System.Windows.Forms.Label
$clockFootnoteLabel.Text = 'Nếu mốc giờ đã qua hôm nay, ứng dụng tự tính sang ngày mai.'
$clockFootnoteLabel.Font = $fontSmall
$clockFootnoteLabel.ForeColor = $cMuted
$clockFootnoteLabel.BackColor = [System.Drawing.Color]::Transparent
$clockFootnoteLabel.TextAlign = 'MiddleCenter'
$clockFootnoteLabel.Location = New-Object System.Drawing.Point(16, 84)
$clockFootnoteLabel.Size = New-Object System.Drawing.Size(368, 22)
$clockFootnoteLabel.Visible = $false
$timePanel.Controls.Add($clockFootnoteLabel)

$quickLabel = New-Object System.Windows.Forms.Label
$quickLabel.Text = 'Chọn nhanh'
$quickLabel.Font = $fontSmall
$quickLabel.ForeColor = $cMuted
$quickLabel.BackColor = [System.Drawing.Color]::Transparent
$quickLabel.TextAlign = 'MiddleLeft'
$quickLabel.Location = New-Object System.Drawing.Point(36, 353)
$quickLabel.Size = New-Object System.Drawing.Size(72, 22)
$card.Controls.Add($quickLabel)

function New-QuickButton {
    param(
        [Parameter(Mandatory = $true)] [string] $Text,
        [Parameter(Mandatory = $true)] [int] $Left
    )

    $button = New-Object CatNapClay.ClayButton
    $button.Text = $Text
    $button.Font = $fontSmallBold
    $button.ForeColor = $cText
    $button.OuterBackColor = $cCard
    $button.FillColor = $script:theme.Chip
    $button.HoverColor = $script:theme.ChipHover
    $button.PressedColor = $script:theme.ChipPressed
    $button.ShadowColor = $script:theme.ChipShadow
    $button.InnerShadowColor = $script:theme.ChipInner
    $button.HighlightColor = $script:theme.ChipHighlight
    $button.CornerRadius = 15
    $button.ShadowPadding = 4
    $button.Location = New-Object System.Drawing.Point($Left, 345)
    $button.Size = New-Object System.Drawing.Size(76, 38)
    $button.AccessibleName = "Chọn nhanh $Text"
    $card.Controls.Add($button)
    return $button
}

$quick15 = New-QuickButton -Text '15 phút' -Left 110
$quick30 = New-QuickButton -Text '30 phút' -Left 190
$quick60 = New-QuickButton -Text '1 giờ' -Left 270
$quick120 = New-QuickButton -Text '2 giờ' -Left 350
$quickButtons = @($quick15, $quick30, $quick60, $quick120)
for ($index = 0; $index -lt $quickButtons.Count; $index++) {
    $quickButtons[$index].TabIndex = $index + 4
}

$quick15.Add_Click({ if (-not $script:isBusy) { $number.Value = 15; $unit.SelectedIndex = 0 } })
$quick30.Add_Click({ if (-not $script:isBusy) { $number.Value = 30; $unit.SelectedIndex = 0 } })
$quick60.Add_Click({ if (-not $script:isBusy) { $number.Value = 1; $unit.SelectedIndex = 1 } })
$quick120.Add_Click({ if (-not $script:isBusy) { $number.Value = 2; $unit.SelectedIndex = 1 } })

$clockQuick22 = New-QuickButton -Text '22:00' -Left 110
$clockQuick23 = New-QuickButton -Text '23:00' -Left 190
$clockQuick00 = New-QuickButton -Text '00:00' -Left 270
$clockQuick01 = New-QuickButton -Text '01:00' -Left 350
$clockQuickButtons = @($clockQuick22, $clockQuick23, $clockQuick00, $clockQuick01)
for ($index = 0; $index -lt $clockQuickButtons.Count; $index++) {
    $clockQuickButtons[$index].TabIndex = $index + 4
    $clockQuickButtons[$index].Visible = $false
}

function Set-ClockPickerTime {
    param(
        [Parameter(Mandatory = $true)] [int] $Hour,
        [Parameter(Mandatory = $true)] [int] $Minute
    )

    $hourPicker.Value = $Hour
    $minutePicker.Value = $Minute
}

$clockQuick22.Add_Click({ if (-not $script:isBusy) { Set-ClockPickerTime -Hour 22 -Minute 0 } })
$clockQuick23.Add_Click({ if (-not $script:isBusy) { Set-ClockPickerTime -Hour 23 -Minute 0 } })
$clockQuick00.Add_Click({ if (-not $script:isBusy) { Set-ClockPickerTime -Hour 0 -Minute 0 } })
$clockQuick01.Add_Click({ if (-not $script:isBusy) { Set-ClockPickerTime -Hour 1 -Minute 0 } })

function Update-DurationPreview {
    try {
        $unitCode = if ($unit.SelectedIndex -eq 1) { 'Hours' } else { 'Minutes' }
        $seconds = ConvertTo-ShutdownSeconds -Amount $number.Value -Unit $unitCode
        $now = Get-Date
        $target = $now.AddSeconds($seconds)
        $dayText = if ($target.Date -eq $now.Date) {
            'hôm nay'
        }
        elseif ($target.Date -eq $now.Date.AddDays(1)) {
            'ngày mai'
        }
        else {
            $target.ToString('dd/MM/yyyy')
        }
        $durationPreviewLabel.Text = "Dự kiến tắt máy lúc $($target.ToString('HH:mm')) ($dayText)"
        $durationPreviewLabel.ForeColor = $script:theme.Muted
    }
    catch {
        $durationPreviewLabel.Text = 'Thời gian vượt giới hạn tối đa 7 ngày.'
        $durationPreviewLabel.ForeColor = $script:theme.Error
    }
}

function Update-ClockPreview {
    try {
        $resolved = ConvertTo-ShutdownSecondsFromTime -Hour ([int]$hourPicker.Value) -Minute ([int]$minutePicker.Value)
        $dayLabel = if ($resolved.IsNextDay) { 'Ngày mai' } else { 'Hôm nay' }
        $totalMinutes = [int][Math]::Ceiling($resolved.Seconds / 60.0)
        $remHours = [int][Math]::Floor($totalMinutes / 60)
        $remMinutes = $totalMinutes % 60
        $remainingText = if ($remHours -gt 0 -and $remMinutes -gt 0) {
            "còn khoảng $remHours giờ $remMinutes phút"
        }
        elseif ($remHours -gt 0) {
            "còn khoảng $remHours giờ"
        }
        else {
            "còn khoảng $remMinutes phút"
        }
        $clockHintLabel.Text = "$dayLabel lúc $($resolved.TargetTime.ToString('HH:mm'))`n($remainingText)"
        $clockHintLabel.ForeColor = $script:theme.Text
        if ($resolved.IsNextDay) {
            $clockHintCard.FillColor = $script:theme.BadgeTomorrowBg
            $clockHintCard.BackColor = $script:theme.BadgeTomorrowBg
            $clockHintCard.InnerShadowColor = $script:theme.BadgeTomorrowInner
            $clockHintCard.HighlightColor = $script:theme.BadgeTomorrowHighlight
        }
        else {
            $clockHintCard.FillColor = $script:theme.BadgeTodayBg
            $clockHintCard.BackColor = $script:theme.BadgeTodayBg
            $clockHintCard.InnerShadowColor = $script:theme.BadgeTodayInner
            $clockHintCard.HighlightColor = $script:theme.BadgeTodayHighlight
        }
        $clockHintCard.Invalidate()
    }
    catch {
        $clockHintLabel.Text = 'Giờ chưa hợp lệ.'
        $clockHintLabel.ForeColor = $script:theme.Error
        $clockHintCard.FillColor = $script:theme.StatusErrBg
        $clockHintCard.BackColor = $script:theme.StatusErrBg
        $clockHintCard.InnerShadowColor = $script:theme.StatusErrInner
        $clockHintCard.HighlightColor = $script:theme.Highlight
        $clockHintCard.Invalidate()
    }
}

$number.Add_ValueChanged({ Update-DurationPreview })
$unit.Add_SelectedIndexChanged({ Update-DurationPreview })
$hourPicker.Add_ValueChanged({ Update-ClockPreview })
$minutePicker.Add_ValueChanged({ Update-ClockPreview })

function Update-ModeButtonAppearance {
    $t = $script:theme
    $isDuration = ($script:scheduleMode -eq 'Duration')

    if ($isDuration) {
        $modeDurationButton.IsFlatBlend = $false
        $modeDurationButton.DrawShadow = $true
        $modeDurationButton.OuterBackColor = $t.Track
        $modeDurationButton.FillColor = $t.Primary
        $modeDurationButton.HoverColor = $t.PrimaryHover
        $modeDurationButton.PressedColor = $t.PrimaryPressed
        $modeDurationButton.ShadowColor = $t.PrimaryShadow
        $modeDurationButton.InnerShadowColor = $t.PrimaryInner
        $modeDurationButton.HighlightColor = $t.PrimaryHighlight
        $modeDurationButton.ForeColor = [System.Drawing.Color]::White

        $modeClockButton.IsFlatBlend = $true
        $modeClockButton.DrawShadow = $false
        $modeClockButton.OuterBackColor = $t.Track
        $modeClockButton.FillColor = $t.Track
        $modeClockButton.HoverColor = $t.TabHover
        $modeClockButton.PressedColor = $t.TabPressed
        $modeClockButton.HighlightColor = $t.Highlight
        $modeClockButton.ForeColor = $t.Muted
    }
    else {
        $modeClockButton.IsFlatBlend = $false
        $modeClockButton.DrawShadow = $true
        $modeClockButton.OuterBackColor = $t.Track
        $modeClockButton.FillColor = $t.Primary
        $modeClockButton.HoverColor = $t.PrimaryHover
        $modeClockButton.PressedColor = $t.PrimaryPressed
        $modeClockButton.ShadowColor = $t.PrimaryShadow
        $modeClockButton.InnerShadowColor = $t.PrimaryInner
        $modeClockButton.HighlightColor = $t.PrimaryHighlight
        $modeClockButton.ForeColor = [System.Drawing.Color]::White

        $modeDurationButton.IsFlatBlend = $true
        $modeDurationButton.DrawShadow = $false
        $modeDurationButton.OuterBackColor = $t.Track
        $modeDurationButton.FillColor = $t.Track
        $modeDurationButton.HoverColor = $t.TabHover
        $modeDurationButton.PressedColor = $t.TabPressed
        $modeDurationButton.HighlightColor = $t.Highlight
        $modeDurationButton.ForeColor = $t.Muted
    }

    $modeDurationButton.Invalidate()
    $modeClockButton.Invalidate()
}

function Set-ScheduleMode {
    param([Parameter(Mandatory = $true)] [ValidateSet('Duration', 'Clock')] [string] $Mode)

    $script:scheduleMode = $Mode
    $isDuration = ($Mode -eq 'Duration')

    $timeSectionLabel.Text = if ($isDuration) { 'Tắt máy sau khoảng thời gian' } else { 'Chọn mốc giờ tắt máy (24h)' }
    $numberWell.Visible = $isDuration
    $unitWell.Visible = $isDuration
    $durationPreviewLabel.Visible = $isDuration
    $timePickerWell.Visible = -not $isDuration
    $clockHintCard.Visible = -not $isDuration
    $clockFootnoteLabel.Visible = -not $isDuration

    foreach ($button in $quickButtons) {
        $button.Visible = $isDuration
    }
    foreach ($button in $clockQuickButtons) {
        $button.Visible = -not $isDuration
    }

    Update-ModeButtonAppearance

    if ($isDuration) {
        Update-DurationPreview
        [void]$number.Focus()
    }
    else {
        Update-ClockPreview
        foreach ($ctrl in @($hourPicker, $minutePicker)) {
            [CatNapClay.NativeTheme]::ApplyControlTheme($ctrl, ($script:themeMode -eq 'Dark'))
        }
        [void]$hourPicker.Focus()
    }
}

$modeDurationButton.Add_Click({ if (-not $script:isBusy) { Set-ScheduleMode -Mode 'Duration' } })
$modeClockButton.Add_Click({ if (-not $script:isBusy) { Set-ScheduleMode -Mode 'Clock' } })

$startButton = New-Object CatNapClay.ClayButton
$startButton.Text = 'BẮT ĐẦU HẸN GIỜ'
$startButton.Font = $fontSemibold
$startButton.ForeColor = [System.Drawing.Color]::White
$startButton.OuterBackColor = $cCard
$startButton.FillColor = $script:theme.Primary
$startButton.HoverColor = $script:theme.PrimaryHover
$startButton.PressedColor = $script:theme.PrimaryPressed
$startButton.ShadowColor = $script:theme.PrimaryShadow
$startButton.InnerShadowColor = $script:theme.PrimaryInner
$startButton.HighlightColor = $script:theme.PrimaryHighlight
$startButton.CornerRadius = 19
$startButton.ShadowPadding = 6
$startButton.Location = New-Object System.Drawing.Point(30, 394)
$startButton.Size = New-Object System.Drawing.Size(262, 56)
$startButton.AccessibleName = 'Bắt đầu hẹn giờ tắt máy'
$startButton.TabIndex = 8
$card.Controls.Add($startButton)

$cancelButton = New-Object CatNapClay.ClayButton
$cancelButton.Text = 'HỦY LỊCH'
$cancelButton.Font = $fontSemibold
$cancelButton.ForeColor = $cError
$cancelButton.OuterBackColor = $cCard
$cancelButton.FillColor = $script:theme.Cancel
$cancelButton.HoverColor = $script:theme.CancelHover
$cancelButton.PressedColor = $script:theme.CancelPressed
$cancelButton.ShadowColor = $script:theme.CancelShadow
$cancelButton.InnerShadowColor = $script:theme.CancelInner
$cancelButton.HighlightColor = $script:theme.CancelHighlight
$cancelButton.CornerRadius = 19
$cancelButton.ShadowPadding = 6
$cancelButton.Location = New-Object System.Drawing.Point(298, 394)
$cancelButton.Size = New-Object System.Drawing.Size(132, 56)
$cancelButton.AccessibleName = 'Hủy lịch tắt máy đang chờ'
$cancelButton.TabIndex = 9
$card.Controls.Add($cancelButton)

$statusBox = New-Object CatNapClay.ClayPanel
$statusBox.Location = New-Object System.Drawing.Point(30, 458)
$statusBox.Size = New-Object System.Drawing.Size(400, 76)
$statusBox.CornerRadius = 20
$statusBox.OuterBackColor = $cCard
$statusBox.FillColor = $script:theme.StatusIdleBg
$statusBox.BackColor = $script:theme.StatusIdleBg
$statusBox.ShadowColor = $cCardShadow
$statusBox.InnerShadowColor = $script:theme.StatusIdleInner
$statusBox.HighlightColor = $script:theme.Highlight
$statusBox.ShadowPadding = 5
$card.Controls.Add($statusBox)

$statusBadge = New-Object CatNapClay.ClayPanel
$statusBadge.Location = New-Object System.Drawing.Point(16, 15)
$statusBadge.Size = New-Object System.Drawing.Size(44, 44)
$statusBadge.CornerRadius = 20
$statusBadge.OuterBackColor = $script:theme.StatusIdleBg
$statusBadge.FillColor = $script:theme.StatusBadgeIdle
$statusBadge.BackColor = $script:theme.StatusBadgeIdle
$statusBadge.ShadowColor = $script:theme.StatusIdleInner
$statusBadge.InnerShadowColor = $script:theme.StatusIdleInner
$statusBadge.HighlightColor = $script:theme.Highlight
$statusBadge.ShadowPadding = 3
$statusBox.Controls.Add($statusBadge)

$statusIcon = New-Object System.Windows.Forms.Label
$statusIcon.Text = '🐱'
$statusIcon.Font = $fontCat
$statusIcon.ForeColor = $cAccentText
$statusIcon.BackColor = [System.Drawing.Color]::Transparent
$statusIcon.TextAlign = 'MiddleCenter'
$statusIcon.Location = New-Object System.Drawing.Point(2, 2)
$statusIcon.Size = New-Object System.Drawing.Size(40, 40)
$statusBadge.Controls.Add($statusIcon)

$status = New-Object System.Windows.Forms.Label
$status.Text = 'Chưa có lịch tắt máy. Mèo con đang chờ lệnh.'
$status.Font = $fontRegular
$status.ForeColor = $cMuted
$status.BackColor = [System.Drawing.Color]::Transparent
$status.TextAlign = 'MiddleLeft'
$status.Location = New-Object System.Drawing.Point(68, 10)
$status.Size = New-Object System.Drawing.Size(312, 52)
$status.AccessibleName = 'Trạng thái hẹn giờ'
$statusBox.Controls.Add($status)

$footer = New-Object System.Windows.Forms.Label
$footer.Text = 'Lịch vẫn hoạt động sau khi bạn đóng cửa sổ.'
$footer.Font = $fontSmall
$footer.ForeColor = $cMuted
$footer.BackColor = [System.Drawing.Color]::Transparent
$footer.TextAlign = 'MiddleCenter'
$footer.Location = New-Object System.Drawing.Point(32, 540)
$footer.Size = New-Object System.Drawing.Size(396, 20)
$card.Controls.Add($footer)

function Apply-StatusTheme {
    $t = $script:theme
    if ($script:statusKind -eq 'Success') {
        $textColor = $t.Success
        $boxBg = $t.StatusOkBg
        $boxInner = $t.StatusOkInner
        $badgeBg = $t.StatusBadgeOk
    }
    elseif ($script:statusKind -eq 'Error') {
        $textColor = $t.Error
        $boxBg = $t.StatusErrBg
        $boxInner = $t.StatusErrInner
        $badgeBg = $t.StatusBadgeErr
    }
    else {
        $textColor = $t.Muted
        $boxBg = $t.StatusIdleBg
        $boxInner = $t.StatusIdleInner
        $badgeBg = $t.StatusBadgeIdle
    }

    $statusIcon.ForeColor = if ($script:statusKind -eq 'Idle') { $t.AccentText } else { $textColor }
    $status.ForeColor = $textColor
    $statusBox.OuterBackColor = $t.Card
    $statusBox.FillColor = $boxBg
    $statusBox.BackColor = $boxBg
    $statusBox.ShadowColor = $t.CardShadow
    $statusBox.InnerShadowColor = $boxInner
    $statusBox.HighlightColor = $t.Highlight
    $statusBadge.OuterBackColor = $boxBg
    $statusBadge.FillColor = $badgeBg
    $statusBadge.BackColor = $badgeBg
    $statusBadge.ShadowColor = $boxInner
    $statusBadge.InnerShadowColor = $boxInner
    $statusBadge.HighlightColor = $t.Highlight
    $statusBox.Invalidate()
    $statusBadge.Invalidate()
}

function Set-Status {
    param(
        [Parameter(Mandatory = $true)] [string] $Icon,
        [Parameter(Mandatory = $true)] [string] $Message,
        [Parameter(Mandatory = $true)] [System.Drawing.Color] $Color
    )

    if ($Color -eq $script:cSuccess) {
        $script:statusKind = 'Success'
    }
    elseif ($Color -eq $script:cError) {
        $script:statusKind = 'Error'
    }
    else {
        $script:statusKind = 'Idle'
    }

    $statusIcon.Text = $Icon
    $status.Text = $Message
    Apply-StatusTheme
}

function Apply-Theme {
    param([Parameter(Mandatory = $true)] [ValidateSet('Light', 'Dark')] [string] $Mode)

    $script:themeMode = $Mode
    $t = $script:themes[$Mode]
    $script:theme = $t
    $isDark = ($Mode -eq 'Dark')

    $script:cCanvas = $t.Canvas
    $script:cCard = $t.Card
    $script:cCardShadow = $t.CardShadow
    $script:cCardInner = $t.CardInner
    $script:cWell = $t.Well
    $script:cWellInner = $t.WellInner
    $script:cTrack = $t.Track
    $script:cTrackInner = $t.TrackInner
    $script:cInputFill = $t.InputFill
    $script:cInputInner = $t.InputInner
    $script:cText = $t.Text
    $script:cMuted = $t.Muted
    $script:cSuccess = $t.Success
    $script:cError = $t.Error
    $script:cAccentText = $t.AccentText

    $form.BackColor = $t.Canvas

    $card.OuterBackColor = $t.Canvas
    $card.FillColor = $t.Card
    $card.BackColor = $t.Card
    $card.ShadowColor = $t.CardShadow
    $card.InnerShadowColor = $t.CardInner
    $card.HighlightColor = $t.Highlight

    $catAvatar.OuterBackColor = $t.Card
    $catAvatar.FillColor = $t.AvatarFill
    $catAvatar.BackColor = $t.AvatarFill
    $catAvatar.ShadowColor = $t.AvatarShadow
    $catAvatar.InnerShadowColor = $t.AvatarInner
    $catAvatar.HighlightColor = $t.AvatarHighlight
    if ($catFallback) {
        $catFallback.ForeColor = $t.AccentText
    }

    $title.ForeColor = $t.Text
    $subtitle.ForeColor = $t.Muted

    $themeToggleButton.Text = if ($isDark) { '☀ Sáng' } else { '🌙 Tối' }
    $themeToggleButton.OuterBackColor = $t.Card
    $themeToggleButton.FillColor = $t.ThemeBtn
    $themeToggleButton.HoverColor = $t.ThemeBtnHover
    $themeToggleButton.PressedColor = $t.ThemeBtnPressed
    $themeToggleButton.ShadowColor = $t.ThemeBtnShadow
    $themeToggleButton.InnerShadowColor = $t.ThemeBtnInner
    $themeToggleButton.HighlightColor = $t.ThemeBtnHighlight
    $themeToggleButton.ForeColor = $t.ThemeBtnText

    $modeTrack.OuterBackColor = $t.Card
    $modeTrack.FillColor = $t.Track
    $modeTrack.BackColor = $t.Track
    $modeTrack.InnerShadowColor = $t.TrackInner
    $modeTrack.HighlightColor = $t.TrackHighlight

    $timePanel.OuterBackColor = $t.Card
    $timePanel.FillColor = $t.Well
    $timePanel.BackColor = $t.Well
    $timePanel.ShadowColor = $t.CardShadow
    $timePanel.InnerShadowColor = $t.WellInner
    $timePanel.HighlightColor = $t.WellHighlight
    $timeSectionLabel.ForeColor = $t.AccentText

    $numberWell.OuterBackColor = $t.Well
    $numberWell.FillColor = $t.InputFill
    $numberWell.BackColor = $t.InputFill
    $numberWell.InnerShadowColor = $t.InputInner
    $numberWell.HighlightColor = $t.InputHighlight
    $number.BackColor = $t.InputFill
    $number.ForeColor = $t.Text

    $unitWell.OuterBackColor = $t.Well
    $unitWell.FillColor = $t.InputFill
    $unitWell.BackColor = $t.InputFill
    $unitWell.InnerShadowColor = $t.InputInner
    $unitWell.HighlightColor = $t.InputHighlight
    $unitCrop.BackColor = $t.InputFill
    $unit.BackColor = $t.InputFill
    $unit.ForeColor = $t.Text
    $unit.ArrowBackColor = $t.InputFill
    $unit.ArrowForeColor = $t.Text

    $timePickerWell.OuterBackColor = $t.Well
    $timePickerWell.FillColor = $t.InputFill
    $timePickerWell.BackColor = $t.InputFill
    $timePickerWell.InnerShadowColor = $t.InputInner
    $timePickerWell.HighlightColor = $t.InputHighlight
    $hourPicker.BackColor = $t.InputFill
    $hourPicker.ForeColor = $t.Text
    $clockColonLabel.BackColor = $t.InputFill
    $clockColonLabel.ForeColor = $t.Text
    $minutePicker.BackColor = $t.InputFill
    $minutePicker.ForeColor = $t.Text

    $clockHintCard.OuterBackColor = $t.Well
    $clockFootnoteLabel.ForeColor = $t.Muted
    $quickLabel.ForeColor = $t.Muted

    foreach ($button in ($quickButtons + $clockQuickButtons)) {
        $button.OuterBackColor = $t.Card
        $button.FillColor = $t.Chip
        $button.HoverColor = $t.ChipHover
        $button.PressedColor = $t.ChipPressed
        $button.ShadowColor = $t.ChipShadow
        $button.InnerShadowColor = $t.ChipInner
        $button.HighlightColor = $t.ChipHighlight
        $button.ForeColor = $t.Text
    }

    $startButton.OuterBackColor = $t.Card
    $startButton.FillColor = $t.Primary
    $startButton.HoverColor = $t.PrimaryHover
    $startButton.PressedColor = $t.PrimaryPressed
    $startButton.ShadowColor = $t.PrimaryShadow
    $startButton.InnerShadowColor = $t.PrimaryInner
    $startButton.HighlightColor = $t.PrimaryHighlight
    $startButton.ForeColor = [System.Drawing.Color]::White

    $cancelButton.OuterBackColor = $t.Card
    $cancelButton.FillColor = $t.Cancel
    $cancelButton.HoverColor = $t.CancelHover
    $cancelButton.PressedColor = $t.CancelPressed
    $cancelButton.ShadowColor = $t.CancelShadow
    $cancelButton.InnerShadowColor = $t.CancelInner
    $cancelButton.HighlightColor = $t.CancelHighlight
    $cancelButton.ForeColor = $t.Error

    $footer.ForeColor = $t.Muted

    Update-ModeButtonAppearance
    Update-DurationPreview
    Update-ClockPreview
    Apply-StatusTheme

    if ($form.IsHandleCreated) {
        [CatNapClay.NativeTheme]::ApplyDarkTitleBar($form.Handle, $isDark)
    }
    foreach ($ctrl in @($number, $hourPicker, $minutePicker, $unit)) {
        [CatNapClay.NativeTheme]::ApplyControlTheme($ctrl, $isDark)
    }

    $form.Invalidate($true)
}

foreach ($ctrl in @($number, $hourPicker, $minutePicker, $unit)) {
    $ctrl.Add_HandleCreated({
        param($sender, $e)
        [CatNapClay.NativeTheme]::ApplyControlTheme($sender, ($script:themeMode -eq 'Dark'))
    })
}

$form.Add_HandleCreated({
    $isDark = ($script:themeMode -eq 'Dark')
    [CatNapClay.NativeTheme]::ApplyDarkTitleBar($form.Handle, $isDark)
    foreach ($ctrl in @($number, $hourPicker, $minutePicker, $unit)) {
        [CatNapClay.NativeTheme]::ApplyControlTheme($ctrl, $isDark)
    }
})

$themeToggleButton.Add_Click({
    if ($script:isBusy) {
        return
    }
    $nextMode = if ($script:themeMode -eq 'Dark') { 'Light' } else { 'Dark' }
    Apply-Theme -Mode $nextMode
    Save-ThemeMode -Mode $nextMode
})

Apply-Theme -Mode (Get-SavedThemeMode)

$previewTimer = New-Object System.Windows.Forms.Timer
$previewTimer.Interval = 15000
$previewTimer.Add_Tick({
    if (-not $script:isBusy) {
        if ($script:scheduleMode -eq 'Clock') {
            Update-ClockPreview
        }
        else {
            Update-DurationPreview
        }
    }
})
$previewTimer.Start()

function Set-BusyUi {
    param([Parameter(Mandatory = $true)] [bool] $Busy)

    $script:isBusy = $Busy
    $form.UseWaitCursor = $Busy
    $themeToggleButton.Enabled = -not $Busy
    $modeDurationButton.Enabled = -not $Busy
    $modeClockButton.Enabled = -not $Busy
    $number.Enabled = -not $Busy
    $unit.Enabled = -not $Busy
    $hourPicker.Enabled = -not $Busy
    $minutePicker.Enabled = -not $Busy
    $startButton.Enabled = -not $Busy
    $cancelButton.Enabled = -not $Busy
    foreach ($button in $quickButtons) {
        $button.Enabled = -not $Busy
    }
    foreach ($button in $clockQuickButtons) {
        $button.Enabled = -not $Busy
    }
}

$operationTimer = New-Object System.Windows.Forms.Timer
$operationTimer.Interval = 100

function Clear-PendingOperation {
    $operationTimer.Stop()

    $process = $script:pendingProcess
    $script:pendingProcess = $null
    $script:pendingAction = $null
    $script:pendingReplacement = $false

    if ($script:operationStopwatch) {
        $script:operationStopwatch.Stop()
        $script:operationStopwatch = $null
    }

    if ($process) {
        $process.Dispose()
    }
}

function Complete-ShutdownFlowTerminal {
    param(
        [Parameter(Mandatory = $true)] [ValidateSet('Schedule', 'Abort')] [string] $Action,
        [Parameter(Mandatory = $true)] [int] $ExitCode,
        [Parameter(Mandatory = $true)] [bool] $WasReplacing,
        [Parameter(Mandatory = $true)] [ValidateSet('Succeeded', 'Finished', 'Failed')] [string] $Outcome
    )

    if ($Outcome -eq 'Failed') {
        if ($Action -eq 'Schedule') {
            Set-Status '😿' "Windows không tạo lịch mới (mã $ExitCode)." $cError
            [void][System.Windows.Forms.MessageBox]::Show(
                $form,
                "Windows không tạo được lịch tắt máy (mã $ExitCode).`nLịch cũ đã được hủy và lịch mới chưa được tạo. Hãy thử lại.",
                'Không thể hẹn giờ',
                [System.Windows.Forms.MessageBoxButtons]::OK,
                [System.Windows.Forms.MessageBoxIcon]::Error
            )
        }
        elseif ($WasReplacing) {
            Set-Status '😿' "Windows không hủy được lịch cũ (mã $ExitCode). Lịch mới chưa được tạo." $cError
            [void][System.Windows.Forms.MessageBox]::Show(
                $form,
                "Windows không hủy được lịch tắt máy cũ (mã $ExitCode).`nLịch tắt máy đang chờ vẫn còn hiệu lực và lịch mới chưa được tạo.",
                'Không thể đặt lại lịch',
                [System.Windows.Forms.MessageBoxButtons]::OK,
                [System.Windows.Forms.MessageBoxIcon]::Error
            )
        }
        else {
            Set-Status '😿' "Windows không hủy được lịch (mã $ExitCode)." $cError
            [void][System.Windows.Forms.MessageBox]::Show(
                $form,
                "Windows không hủy được lịch tắt máy (mã $ExitCode).",
                'Không thể hủy lịch',
                [System.Windows.Forms.MessageBoxButtons]::OK,
                [System.Windows.Forms.MessageBoxIcon]::Error
            )
        }
        return
    }

    if ($Action -eq 'Schedule') {
        $target = if ($null -ne $script:requestedTargetTime) {
            $script:requestedTargetTime
        }
        else {
            (Get-Date).AddSeconds($script:requestedSeconds)
        }
        $targetText = $target.ToString('HH:mm - dd/MM/yyyy')
        Set-Status '😺' "Đã hẹn tắt máy lúc $targetText.`nBạn có thể đóng cửa sổ này." $cSuccess
        [void][System.Windows.Forms.MessageBox]::Show(
            $form,
            "Đã hẹn tắt máy lúc $targetText.`n`nĐến giờ, Windows sẽ đóng game và các ứng dụng đang chạy.",
            'Đã hẹn giờ',
            [System.Windows.Forms.MessageBoxButtons]::OK,
            [System.Windows.Forms.MessageBoxIcon]::Information
        )
        return
    }

    if ($Outcome -eq 'Succeeded') {
        Set-Status '😸' 'Đã hủy lịch tắt máy đang chờ.' $cSuccess
        [void][System.Windows.Forms.MessageBox]::Show(
            $form,
            'Đã hủy lịch tắt máy đang chờ.',
            'Đã hủy lịch',
            [System.Windows.Forms.MessageBoxButtons]::OK,
            [System.Windows.Forms.MessageBoxIcon]::Information
        )
    }
    else {
        Set-Status '🐱' 'Hiện không có lịch tắt máy nào để hủy.' $cMuted
        [void][System.Windows.Forms.MessageBox]::Show(
            $form,
            'Hiện không có lịch tắt máy nào để hủy.',
            'Không có lịch chờ',
            [System.Windows.Forms.MessageBoxButtons]::OK,
            [System.Windows.Forms.MessageBoxIcon]::Information
        )
    }
}

function Complete-Operation {
    param([Parameter(Mandatory = $true)] [int] $ExitCode)

    $action = $script:pendingAction
    $wasReplacing = $script:pendingReplacement
    Clear-PendingOperation

    $setBusy = { param([bool] $Busy); Set-BusyUi $Busy }.GetNewClosure()
    $startSchedule = {
        param([Int64] $Seconds)
        Start-Operation -Action Schedule -Seconds $Seconds -StatusMessage 'Đang tạo lịch tắt máy mới…'
    }.GetNewClosure()
    $complete = {
        param($Transition)
        Complete-ShutdownFlowTerminal -Action $action -ExitCode $ExitCode -WasReplacing $wasReplacing -Outcome $Transition.Outcome
    }.GetNewClosure()

    [void](Invoke-ShutdownFlowTransition `
        -CompletedAction $action `
        -ExitCode $ExitCode `
        -IsReplacement $wasReplacing `
        -RequestedSeconds $script:requestedSeconds `
        -SetBusy $setBusy `
        -StartSchedule $startSchedule `
        -Complete $complete)
}

function Fail-PendingOperation {
    param([Parameter(Mandatory = $true)] [string] $Message)

    Clear-PendingOperation
    Set-BusyUi $false
    Set-Status '😿' $Message $cError
    [void][System.Windows.Forms.MessageBox]::Show(
        $form,
        $Message,
        'Lỗi chương trình',
        [System.Windows.Forms.MessageBoxButtons]::OK,
        [System.Windows.Forms.MessageBoxIcon]::Error
    )
}

$operationTimer.Add_Tick({
    try {
        if (-not $script:pendingProcess) {
            $operationTimer.Stop()
            return
        }

        if ($script:pendingProcess.HasExited) {
            $exitCode = $script:pendingProcess.ExitCode
            Complete-Operation -ExitCode $exitCode
            return
        }

        if ($script:operationStopwatch.ElapsedMilliseconds -ge 3000) {
            Fail-PendingOperation 'Không nhận được kết quả từ Windows trong 3 giây. Ứng dụng không hủy lệnh đang gửi; nếu cần, hãy mở lại và bấm HỦY LỊCH.'
        }
    }
    catch {
        Fail-PendingOperation "Không thể theo dõi lệnh hệ thống: $($_.Exception.Message)"
    }
})

function Start-Operation {
    param(
        [Parameter(Mandatory = $true)] [ValidateSet('Schedule', 'Abort')] [string] $Action,
        [Int64] $Seconds = 0,
        [string] $StatusMessage = 'Đang gửi lệnh tới Windows…'
    )

    Set-BusyUi $true
    Set-Status '🐾' $StatusMessage $cMuted
    $script:pendingAction = $Action

    try {
        $script:pendingProcess = Start-ShutdownCommand -Action $Action -Seconds $Seconds
        $script:operationStopwatch = [System.Diagnostics.Stopwatch]::StartNew()
        $operationTimer.Start()
    }
    catch {
        Fail-PendingOperation "Không thể gửi lệnh tới Windows: $($_.Exception.Message)"
    }
}

function Start-ScheduleReplacement {
    param(
        [Parameter(Mandatory = $true)] [Int64] $Seconds,
        [Nullable[DateTime]] $TargetTime = $null
    )

    $script:requestedSeconds = $Seconds
    $script:requestedTargetTime = $TargetTime
    $script:pendingReplacement = $true
    Start-Operation -Action Abort -StatusMessage 'Đang hủy lịch cũ để tạo lịch mới…'
}

$startButton.Add_Click({
    if ($script:isBusy) {
        return
    }

    try {
        if ($script:scheduleMode -eq 'Clock') {
            $selectedHour = [int]$hourPicker.Value
            $selectedMinute = [int]$minutePicker.Value
            $resolved = ConvertTo-ShutdownSecondsFromTime -Hour $selectedHour -Minute $selectedMinute
            $dayNote = if ($resolved.IsNextDay) { 'ngày mai' } else { 'hôm nay' }
            $targetText = $resolved.TargetTime.ToString('HH:mm - dd/MM/yyyy')

            $confirmation = [System.Windows.Forms.MessageBox]::Show(
                $form,
                "Hẹn tắt máy vào lúc $targetText ($dayNote)?`n`nLịch tắt máy đang chờ hiện có (kể cả lịch do ứng dụng khác tạo) sẽ được thay thế bằng lịch mới.`nKhi đến giờ, Windows sẽ đóng game và ứng dụng đang chạy. Hãy chắc rằng bạn không có dữ liệu chưa lưu.",
                'Xác nhận hẹn giờ',
                [System.Windows.Forms.MessageBoxButtons]::YesNo,
                [System.Windows.Forms.MessageBoxIcon]::Warning,
                [System.Windows.Forms.MessageBoxDefaultButton]::Button2
            )

            if ($confirmation -eq [System.Windows.Forms.DialogResult]::Yes) {
                $freshResolved = ConvertTo-ShutdownSecondsFromTime -Hour $selectedHour -Minute $selectedMinute
                Start-ScheduleReplacement -Seconds $freshResolved.Seconds -TargetTime $freshResolved.TargetTime
            }
            return
        }

        $unitCode = if ($unit.SelectedIndex -eq 1) { 'Hours' } else { 'Minutes' }
        $seconds = ConvertTo-ShutdownSeconds -Amount $number.Value -Unit $unitCode
        $description = if ($unitCode -eq 'Hours') { "$($number.Value) giờ" } else { "$($number.Value) phút" }

        $confirmation = [System.Windows.Forms.MessageBox]::Show(
            $form,
            "Hẹn tắt máy sau $description?`n`nLịch tắt máy đang chờ hiện có (kể cả lịch do ứng dụng khác tạo) sẽ được thay thế bằng lịch mới.`nKhi đến giờ, Windows sẽ đóng game và ứng dụng đang chạy. Hãy chắc rằng bạn không có dữ liệu chưa lưu.",
            'Xác nhận hẹn giờ',
            [System.Windows.Forms.MessageBoxButtons]::YesNo,
            [System.Windows.Forms.MessageBoxIcon]::Warning,
            [System.Windows.Forms.MessageBoxDefaultButton]::Button2
        )

        if ($confirmation -eq [System.Windows.Forms.DialogResult]::Yes) {
            Start-ScheduleReplacement -Seconds $seconds
        }
    }
    catch {
        $message = "Thời gian không hợp lệ: $($_.Exception.Message)"
        Set-Status '😿' $message $cError
        [void][System.Windows.Forms.MessageBox]::Show(
            $form,
            $message,
            'Thời gian không hợp lệ',
            [System.Windows.Forms.MessageBoxButtons]::OK,
            [System.Windows.Forms.MessageBoxIcon]::Warning
        )
    }
})

$cancelButton.Add_Click({
    if (-not $script:isBusy) {
        $confirmation = [System.Windows.Forms.MessageBox]::Show(
            $form,
            'Hủy lịch tắt máy Windows đang chờ? Nếu lịch được tạo bởi ứng dụng khác, lịch đó cũng sẽ bị hủy.',
            'Xác nhận hủy lịch',
            [System.Windows.Forms.MessageBoxButtons]::YesNo,
            [System.Windows.Forms.MessageBoxIcon]::Warning,
            [System.Windows.Forms.MessageBoxDefaultButton]::Button2
        )
        if ($confirmation -eq [System.Windows.Forms.DialogResult]::Yes) {
            Start-Operation -Action Abort
        }
    }
})

$form.Add_FormClosing({
    param($sender, $eventArgs)
    if ($script:isBusy) {
        $eventArgs.Cancel = $true
        [void][System.Windows.Forms.MessageBox]::Show(
            $form,
            'Đang chờ Windows xác nhận lệnh. Vui lòng thử đóng lại sau giây lát.',
            'Đang xử lý',
            [System.Windows.Forms.MessageBoxButtons]::OK,
            [System.Windows.Forms.MessageBoxIcon]::Information
        )
    }
})

$form.Add_Shown({
    $number.Focus()
})

try {
    [System.Windows.Forms.Application]::Run($form)
}
finally {
    $previewTimer.Stop()
    $previewTimer.Dispose()
    $operationTimer.Stop()
    $operationTimer.Dispose()
    if ($script:pendingProcess) {
        $script:pendingProcess.Dispose()
    }
    $form.Dispose()
    if ($script:catAvatarImage) {
        $script:catAvatarImage.Dispose()
    }
    if ($script:appIcon) {
        $script:appIcon.Dispose()
    }
    foreach ($font in $script:ownedFonts) {
        $font.Dispose()
    }
}
