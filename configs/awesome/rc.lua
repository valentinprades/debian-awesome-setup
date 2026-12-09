-- Configuration AwesomeWM - debian-awesome-setup
pcall(require, "luarocks.loader")

local gears = require("gears")
local awful = require("awful")
require("awful.autofocus")
local wibox = require("wibox")
local beautiful = require("beautiful")
local naughty = require("naughty")
local hotkeys_popup = require("awful.hotkeys_popup")
require("awful.hotkeys_popup.keys")

-- Gestion des erreurs au démarrage
if awesome.startup_errors then
    naughty.notify({
        preset = naughty.config.presets.critical,
        title = "Erreur de configuration AwesomeWM",
        text = awesome.startup_errors
    })
end

do
    local in_error = false
    awesome.connect_signal("debug::error", function (err)
        if in_error then return end
        in_error = true
        naughty.notify({
            preset = naughty.config.presets.critical,
            title = "Erreur Lua détectée",
            text = tostring(err)
        })
        in_error = false
    end)
end

-- Chargement du thème personnalisé
beautiful.init(gears.filesystem.get_configuration_dir() .. "theme.lua")

-- Paramètres globaux modifiable par awesome-tune
local show_titlebars = false

-- Applications par défaut
terminal = "alacritty"
editor = os.getenv("EDITOR") or "nano"
editor_cmd = terminal .. " -e " .. editor
browser = "x-www-browser"
filemanager = "thunar"

-- Touche Mod principale : Super (Touche Windows)
modkey = "Mod4"

-- Dispositions disponibles (Tiling en premier)
awful.layout.layouts = {
    awful.layout.suit.tile,
    awful.layout.suit.tile.left,
    awful.layout.suit.tile.bottom,
    awful.layout.suit.fair,
    awful.layout.suit.max,
    awful.layout.suit.floating,
}

-- Menu clic droit
myawesomemenu = {
   { "Raccourcis (Win+F1)", function() awful.spawn("awesome-cheatsheet") end },
   { "Réglages (awesome-tune)", function() awful.spawn(terminal .. " --class awesome-tune -e awesome-tune") end },
   { "Recharger Awesome", awesome.restart },
   { "Quitter session", function() awesome.quit() end },
}

mymainmenu = awful.menu({
    items = {
        { "Terminal", terminal },
        { "Navigateur", browser },
        { "Fichiers (Thunar)", filemanager },
        { "Applications (Rofi)", function() awful.spawn("rofi -show drun") end },
        { "AwesomeWM", myawesomemenu, beautiful.awesome_icon },
    }
})

mylauncher = awful.widget.launcher({
    image = beautiful.awesome_icon,
    menu = mymainmenu
})

-- Widgets du tableau de bord supérieur (wibar)
-- 1. Horloge + Calendrier interactif au clic/survol
mytextclock = wibox.widget.textclock(" %a %d %b  %H:%M ")
local month_calendar = awful.widget.calendar_popup.month({
    style_month = { border_width = 2, border_color = "#5294e2", bg_color = "#141821" },
    style_header = { fg_color = "#5294e2", bg_color = "#1f2636" },
    style_focus = { fg_color = "#ffffff", bg_color = "#5294e2" }
})
month_calendar:attach(mytextclock, "tr")

-- 2. Indicateur léger CPU & RAM (mise à jour toutes les 5s en Lua pur)
local sysmon_widget = wibox.widget {
    markup = "<span color='#94a3b8'> CPU --% | RAM --% </span>",
    align  = "center",
    valign = "center",
    widget = wibox.widget.textbox
}

gears.timer {
    timeout   = 5,
    call_now  = true,
    autostart = true,
    callback  = function()
        awful.spawn.easy_async_with_shell(
            "awk '/^cpu /{u=$2+$4; t=$2+$4+$5; if (NR==1){u1=u; t1=t;} else printf \"%.0f\", ($2+$4-u1)*100/($2+$4+$5-t1)}' <(grep '^cpu ' /proc/stat; sleep 0.2; grep '^cpu ' /proc/stat); echo -n ' '; free | awk '/Mem:/ {printf \"%.0f\", $3/$2 * 100}'",
            function(stdout)
                local cpu, ram = stdout:match("(%d+)%s+(%d+)")
                if cpu and ram then
                    sysmon_widget.markup = string.format(
                        "<span color='#7dd3fc'> CPU %s%%</span> <span color='#475569'>|</span> <span color='#a7f3d0'>RAM %s%% </span>",
                        cpu, ram
                    )
                end
            end
        )
    end
}

-- Boutons de gestion des tags (bureaux virtuels)
local taglist_buttons = gears.table.join(
    awful.button({ }, 1, function(t) t:view_only() end),
    awful.button({ modkey }, 1, function(t)
        if client.focus then client.focus:move_to_tag(t) end
    end),
    awful.button({ }, 3, awful.tag.viewtoggle),
    awful.button({ }, 4, function(t) awful.tag.viewnext(t.screen) end),
    awful.button({ }, 5, function(t) awful.tag.viewprev(t.screen) end)
)

local tasklist_buttons = gears.table.join(
    awful.button({ }, 1, function (c)
        if c == client.focus then
            c.minimized = true
        else
            c:emit_signal("request::activate", "tasklist", {raise = true})
        end
    end),
    awful.button({ }, 3, function()
        awful.menu.client_list({ theme = { width = 250 } })
    end),
    awful.button({ }, 4, function () awful.client.focus.byidx(1) end),
    awful.button({ }, 5, function () awful.client.focus.byidx(-1) end)
)

awful.screen.connect_for_each_screen(function(s)
    -- 9 bureaux virtuels par défaut
    awful.tag({ " 1 ", " 2 ", " 3 ", " 4 ", " 5 ", " 6 ", " 7 ", " 8 ", " 9 " }, s, awful.layout.layouts[1])

    s.mypromptbox = awful.widget.prompt()
    s.mylayoutbox = awful.widget.layoutbox(s)
    s.mylayoutbox:buttons(gears.table.join(
        awful.button({ }, 1, function () awful.layout.inc( 1) end),
        awful.button({ }, 3, function () awful.layout.inc(-1) end)
    ))

    s.mytaglist = awful.widget.taglist {
        screen  = s,
        filter  = awful.widget.taglist.filter.all,
        buttons = taglist_buttons
    }

    s.mytasklist = awful.widget.tasklist {
        screen  = s,
        filter  = awful.widget.tasklist.filter.currenttags,
        buttons = tasklist_buttons
    }

    -- Création de la barre supérieure
    s.mywibox = awful.wibar({ position = "top", screen = s, height = beautiful.wibar_height })

    s.mywibox:setup {
        layout = wibox.layout.align.horizontal,
        { -- Gauche
            layout = wibox.layout.fixed.horizontal,
            mylauncher,
            s.mytaglist,
            s.mypromptbox,
        },
        s.mytasklist, -- Centre
        { -- Droite
            layout = wibox.layout.fixed.horizontal,
            sysmon_widget,
            wibox.widget.systray(),
            mytextclock,
            s.mylayoutbox,
        },
    }
end)

-- Raccourcis souris sur le bureau
root.buttons(gears.table.join(
    awful.button({ }, 3, function () mymainmenu:toggle() end),
    awful.button({ }, 4, awful.tag.viewnext),
    awful.button({ }, 5, awful.tag.viewprev)
))

-- Raccourcis clavier globaux (Adaptés clavier Windows AZERTY)
globalkeys = gears.table.join(
    -- Aide & Menus
    awful.key({ modkey,           }, "F1",     function() awful.spawn("awesome-cheatsheet") end,
              {description = "Aide-mémoire raccourcis personnalisés", group = "Aide"}),
    awful.key({ modkey,           }, "s",      hotkeys_popup.show_help,
              {description = "Tous les raccourcis AwesomeWM", group = "Aide"}),

    -- Navigation entre bureaux virtuels
    awful.key({ modkey,           }, "Left",   awful.tag.viewprev,
              {description = "Bureau précédent", group = "Bureaux"}),
    awful.key({ modkey,           }, "Right",  awful.tag.viewnext,
              {description = "Bureau suivant", group = "Bureaux"}),
    awful.key({ modkey,           }, "Escape", awful.tag.history.restore,
              {description = "Revenir au bureau précédent", group = "Bureaux"}),

    -- Focus fenêtres
    awful.key({ modkey,           }, "j", function () awful.client.focus.byidx( 1) end,
              {description = "Fenêtre suivante", group = "Fenêtres"}),
    awful.key({ modkey,           }, "k", function () awful.client.focus.byidx(-1) end,
              {description = "Fenêtre précédente", group = "Fenêtres"}),

    -- Réorganisation du tiling
    awful.key({ modkey, "Shift"   }, "j", function () awful.client.swap.byidx(  1) end,
              {description = "Échanger avec fenêtre suivante", group = "Fenêtres"}),
    awful.key({ modkey, "Shift"   }, "k", function () awful.client.swap.byidx( -1) end,
              {description = "Échanger avec fenêtre précédente", group = "Fenêtres"}),
    awful.key({ modkey,           }, "l", function () awful.tag.incmwfact( 0.05) end,
              {description = "Agrandir zone principale", group = "Disposition"}),
    awful.key({ modkey,           }, "h", function () awful.tag.incmwfact(-0.05) end,
              {description = "Réduire zone principale", group = "Disposition"}),
    awful.key({ modkey,           }, "space", function () awful.layout.inc( 1) end,
              {description = "Changer disposition (Tiling/Float)", group = "Disposition"}),
    awful.key({ modkey, "Shift"   }, "space", function () awful.layout.inc(-1) end,
              {description = "Disposition précédente", group = "Disposition"}),

    -- Applications dédiées
    awful.key({ modkey,           }, "Return", function () awful.spawn(terminal) end,
              {description = "Ouvrir le terminal (Alacritty)", group = "Applications"}),
    awful.key({ modkey,           }, "r",      function () awful.spawn("rofi -show drun") end,
              {description = "Lanceur d'applications (Rofi)", group = "Applications"}),
    awful.key({ modkey,           }, "e",      function () awful.spawn(filemanager) end,
              {description = "Explorateur de fichiers (Thunar)", group = "Applications"}),
    awful.key({ modkey,           }, "b",      function () awful.spawn(browser) end,
              {description = "Ouvrir le navigateur Web", group = "Applications"}),
    awful.key({                   }, "Print",  function () awful.spawn("flameshot gui") end,
              {description = "Capture d'écran (Flameshot)", group = "Applications"}),

    -- Session, Verrouillage & Réglages
    awful.key({ modkey,           }, "x",      function () awful.spawn("awesome-powermenu") end,
              {description = "Menu d'alimentation (PowerMenu)", group = "Session"}),
    awful.key({ modkey, "Shift"   }, "l",      function () awful.spawn("i3lock -c 141821") end,
              {description = "Verrouiller l'écran", group = "Session"}),
    awful.key({ modkey, "Control" }, "r",      awesome.restart,
              {description = "Recharger AwesomeWM", group = "Session"}),
    awful.key({ modkey, "Shift"   }, "q",      awesome.quit,
              {description = "Quitter la session", group = "Session"}),

    -- Restaurer fenêtre minimisée
    awful.key({ modkey, "Control" }, "n",
              function ()
                  local c = awful.client.restore()
                  if c then
                    c:emit_signal("request::activate", "key.unminimize", {raise = true})
                  end
              end,
              {description = "Restaurer fenêtre minimisée", group = "Fenêtres"})
)

-- Raccourcis par fenêtre active
clientkeys = gears.table.join(
    awful.key({ modkey,           }, "f",
        function (c)
            c.fullscreen = not c.fullscreen
            c:raise()
        end,
        {description = "Basculer plein écran", group = "Fenêtres"}),
    awful.key({ modkey, "Shift"   }, "c",      function (c) c:kill() end,
              {description = "Fermer la fenêtre active", group = "Fenêtres"}),
    awful.key({ modkey, "Control" }, "space",  awful.client.floating.toggle,
              {description = "Basculer mode flottant", group = "Fenêtres"}),
    awful.key({ modkey, "Control" }, "Return", function (c) c:swap(awful.client.getmaster()) end,
              {description = "Passer en fenêtre principale", group = "Fenêtres"}),
    awful.key({ modkey,           }, "t",      function (c) awful.titlebar.toggle(c) end,
              {description = "Afficher/Masquer barre de titre", group = "Fenêtres"}),
    awful.key({ modkey,           }, "n",      function (c) c.minimized = true end,
              {description = "Minimiser la fenêtre", group = "Fenêtres"}),
    awful.key({ modkey,           }, "m",
        function (c)
            c.maximized = not c.maximized
            c:raise()
        end,
        {description = "Maximiser la fenêtre", group = "Fenêtres"})
)

-- Navigation directe par chiffres (1 à 9 sur clavier AZERTY)
for i = 1, 9 do
    globalkeys = gears.table.join(globalkeys,
        awful.key({ modkey }, "#" .. i + 9,
                  function ()
                        local screen = awful.screen.focused()
                        local tag = screen.tags[i]
                        if tag then tag:view_only() end
                  end,
                  {description = "Aller au bureau #"..i, group = "Bureaux"}),
        awful.key({ modkey, "Control" }, "#" .. i + 9,
                  function ()
                      local screen = awful.screen.focused()
                      local tag = screen.tags[i]
                      if tag then awful.tag.viewtoggle(tag) end
                  end,
                  {description = "Afficher aussi le bureau #"..i, group = "Bureaux"}),
        awful.key({ modkey, "Shift" }, "#" .. i + 9,
                  function ()
                      if client.focus then
                          local tag = client.focus.screen.tags[i]
                          if tag then client.focus:move_to_tag(tag) end
                     end
                  end,
                  {description = "Déplacer fenêtre vers bureau #"..i, group = "Bureaux"})
    )
end

clientbuttons = gears.table.join(
    awful.button({ }, 1, function (c)
        c:emit_signal("request::activate", "mouse_click", {raise = true})
    end),
    awful.button({ modkey }, 1, function (c)
        c:emit_signal("request::activate", "mouse_click", {raise = true})
        awful.mouse.client.move(c)
    end),
    awful.button({ modkey }, 3, function (c)
        c:emit_signal("request::activate", "mouse_click", {raise = true})
        awful.mouse.client.resize(c)
    end)
)

root.keys(globalkeys)

-- Règles intelligentes de placement des fenêtres
awful.rules.rules = {
    -- Règle globale par défaut
    { rule = { },
      properties = {
          border_width = beautiful.border_width,
          border_color = beautiful.border_normal,
          focus = awful.client.focus.filter,
          raise = true,
          keys = clientkeys,
          buttons = clientbuttons,
          screen = awful.screen.preferred,
          placement = awful.placement.no_overlap+awful.placement.no_offscreen
      }
    },

    -- Applications utilitaires toujours en mode flottant centré
    { rule_any = {
        instance = { "pinentry" },
        class = {
          "Pavucontrol",
          "Lxpolkit",
          "lxqt-policykit",
          "awesome-tune",
          "awesome-cheatsheet",
          "Gnome-calculator",
          "Arandr",
          "Nm-connection-editor"
        },
        name = { "Event Tester" },
        role = { "pop-up" }
      },
      properties = { floating = true, placement = awful.placement.centered }
    },

    -- Gestion des barres de titre (désactivées par défaut pour un look sobre)
    { rule_any = { type = { "normal", "dialog" } },
      properties = { titlebars_enabled = show_titlebars }
    },
}

-- Définition de la barre de titre (si activée via Win + T ou awesome-tune)
client.connect_signal("request::titlebars", function(c)
    local buttons = gears.table.join(
        awful.button({ }, 1, function()
            c:emit_signal("request::activate", "titlebar", {raise = true})
            awful.mouse.client.move(c)
        end),
        awful.button({ }, 3, function()
            c:emit_signal("request::activate", "titlebar", {raise = true})
            awful.mouse.client.resize(c)
        end)
    )

    awful.titlebar(c, { size = 24 }) : setup {
        { awful.titlebar.widget.iconwidget(c), buttons = buttons, layout = wibox.layout.fixed.horizontal },
        { { align = "center", widget = awful.titlebar.widget.titlewidget(c) }, buttons = buttons, layout = wibox.layout.flex.horizontal },
        {
            awful.titlebar.widget.floatingbutton(c),
            awful.titlebar.widget.maximizedbutton(c),
            awful.titlebar.widget.closebutton(c),
            layout = wibox.layout.fixed.horizontal()
        },
        layout = wibox.layout.align.horizontal
    }
end)

-- Bordure active / inactive
client.connect_signal("focus", function(c) c.border_color = beautiful.border_focus end)
client.connect_signal("unfocus", function(c) c.border_color = beautiful.border_normal end)

-- Applications lancées automatiquement au démarrage de la session
local autostart_cmds = {
    "xrdb -merge ~/.Xresources",
    "~/.fehbg",
    "numlockx on",
    "picom -b --config ~/.config/picom/picom.conf",
    "nm-applet",
    "volumeicon",
    -- Agent PolicyKit (compatibilité Debian 12 & Debian 13 Trixie)
    "if command -v lxpolkit >/dev/null; then lxpolkit; elif command -v lxqt-policykit >/dev/null; then lxqt-policykit; elif [ -x /usr/lib/mate-polkit/polkit-mate-authentication-agent-1 ]; then /usr/lib/mate-polkit/polkit-mate-authentication-agent-1; fi",
    -- Gestionnaire de presse-papiers (compatibilité Debian 12 & Debian 13 Trixie)
    "if command -v parcellite >/dev/null; then parcellite; elif command -v xfce4-clipman >/dev/null; then xfce4-clipman; elif command -v copyq >/dev/null; then copyq; fi",
    -- Agents invités (lancés uniquement s'ils sont installés)
    "command -v vmware-user-suid-wrapper >/dev/null && vmware-user-suid-wrapper",
    "command -v VBoxClient-all >/dev/null && VBoxClient-all",
    "command -v spice-vdagent >/dev/null && spice-vdagent",
    -- Désactiver la mise en veille écran X11 en machine virtuelle
    "if [ \"$(systemd-detect-virt)\" != \"none\" ]; then xset s off -dpms; fi"
}

for _, cmd in ipairs(autostart_cmds) do
    awful.spawn.with_shell(cmd)
end
