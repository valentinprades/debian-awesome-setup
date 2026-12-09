---------------------------
-- Thème sombre AwesomeWM --
-- debian-awesome-setup  --
---------------------------

local theme_assets = require("beautiful.theme_assets")
local xresources = require("beautiful.xresources")
local dpi = xresources.apply_dpi
local gfs = require("gears.filesystem")
local themes_path = gfs.get_themes_dir()

local theme = {}

-- Police dynamique (modifiée automatiquement par install.sh et awesome-tune)
theme.font          = "JetBrainsMono Nerd Font 10"

-- Palette sombre sobre (inspirée Catppuccin Mocha / Nord sombre)
theme.bg_normal     = "#141821"
theme.bg_focus      = "#1f2636"
theme.bg_urgent     = "#d9534f"
theme.bg_minimize   = "#0f1219"
theme.bg_systray    = theme.bg_normal

theme.fg_normal     = "#cbd5e1"
theme.fg_focus      = "#ffffff"
theme.fg_urgent     = "#ffffff"
theme.fg_minimize   = "#64748b"

-- Espacement et bordures des fenêtres (tiling)
theme.useless_gap   = dpi(4)
theme.border_width  = dpi(2)
theme.border_normal = "#263042"
theme.border_focus  = "#5294e2"
theme.border_marked = "#e5a50a"

-- Barre supérieure (wibar)
theme.wibar_height  = dpi(28)

-- Notifications (naughty)
theme.notification_font         = theme.font
theme.notification_bg           = "#1a202c"
theme.notification_fg           = "#f1f5f9"
theme.notification_border_width = dpi(2)
theme.notification_border_color = "#5294e2"
theme.notification_margin       = dpi(10)
theme.notification_max_width    = dpi(420)

-- Carrés indicateurs de tags
local taglist_square_size = dpi(5)
theme.taglist_squares_sel = theme_assets.taglist_squares_sel(
    taglist_square_size, theme.fg_focus
)
theme.taglist_squares_unsel = theme_assets.taglist_squares_unsel(
    taglist_square_size, theme.fg_normal
)

-- Menu clic droit
theme.menu_submenu_icon = themes_path.."default/submenu.png"
theme.menu_height = dpi(24)
theme.menu_width  = dpi(180)

-- Icônes de disposition (Tiling, Floating, etc.)
theme.layout_fairh      = themes_path.."default/layouts/fairhw.png"
theme.layout_fairv      = themes_path.."default/layouts/fairvw.png"
theme.layout_floating   = themes_path.."default/layouts/floatingw.png"
theme.layout_magnifier  = themes_path.."default/layouts/magnifierw.png"
theme.layout_max        = themes_path.."default/layouts/maxw.png"
theme.layout_fullscreen = themes_path.."default/layouts/fullscreenw.png"
theme.layout_tilebottom = themes_path.."default/layouts/tilebottomw.png"
theme.layout_tileleft   = themes_path.."default/layouts/tileleftw.png"
theme.layout_tile       = themes_path.."default/layouts/tilew.png"
theme.layout_tiletop    = themes_path.."default/layouts/tiletopw.png"
theme.layout_spiral     = themes_path.."default/layouts/spiralw.png"
theme.layout_dwindle    = themes_path.."default/layouts/dwindlew.png"
theme.layout_cornernw   = themes_path.."default/layouts/cornernww.png"
theme.layout_cornerne   = themes_path.."default/layouts/cornernew.png"
theme.layout_cornersw   = themes_path.."default/layouts/cornersww.png"
theme.layout_cornerse   = themes_path.."default/layouts/cornersew.png"

theme.awesome_icon = theme_assets.awesome_icon(
    theme.menu_height, theme.bg_focus, theme.fg_focus
)

theme.icon_theme = "Papirus-Dark"

return theme
