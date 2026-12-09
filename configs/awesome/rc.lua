-- Configuration AwesomeWM v2.1 - debian-awesome-setup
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

-- Paramètres globaux pilotés par awesome-tune
local show_titlebars = false
local assign_apps_to_tags = true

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

-- Fonction Scratchpad : terminal flottant déroulant (Win + ² / twosuperior)
local function toggle_scratchpad()
    local matcher = function(c)
        return awful.rules.match(c, { instance = "scratchpad" })
    end
    for _, c in ipairs(client.get()) do
        if matcher(c) then
            if c.first_tag == awful.screen.focused().selected_tag and not c.minimized then
                c.minimized = true
            else
                c:move_to_tag(awful.screen.focused().selected_tag)
                c.minimized = false
                c:raise()
                client.focus = c
            end
            return
        end
    end
    awful.spawn(terminal .. " --class scratchpad,scratchpad")
end

-- Menu clic droit
myawesomemenu = {
   { "Raccourcis (Win+F1)", function() awful.spawn("awesome-cheatsheet") end },
   { "Réglages (awesome-tune)", function() awful.spawn(terminal .. " --class awesome-tune -e awesome-tune") end },
   { "Écrans (Win+P)", function() awful.spawn("awesome-display") end },
   { "Recharger Awesome", awesome.restart },
   { "Quitter session", function() awesome.quit() end },
}

mymainmenu = awful.menu({
    items = {
        { "Terminal", terminal },
        { "Scratchpad (Win+²)", toggle_scratchpad },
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
-- 1. Horloge + Calendrier interactif
mytextclock = wibox.widget.textclock(" %a %d %b  %H:%M ")
local month_calendar = awful.widget.calendar_popup.month({
    style_month = { border_width = 2, border_color = beautiful.border_focus, bg_color = beautiful.bg_normal },
    style_header = { fg_color = beautiful.border_focus, bg_color = beautiful.bg_focus },
    style_focus = { fg_color = "#ffffff", bg_color = beautiful.border_focus }
})
month_calendar:attach(mytextclock, "tr")

-- 2. Indicateur léger CPU & RAM (100% POSIX /bin/sh compatible dash)
local sysmon_widget = wibox.widget {
    markup = "<span color='#94a3b8'> CPU --% | RAM --% </span>",
    align  = "center",
    valign = "center",
    widget = wibox.widget.textbox
}

local sysmon_cmd = [[
{ grep '^cpu ' /proc/stat; sleep 0.2; grep '^cpu ' /proc/stat; } | awk '
NR==1 { u1=$2+$4; t1=$2+$4+$5 }
NR==2 {
    dt=($2+$4+$5)-t1;
    if (dt>0) printf "%.0f", (($2+$4)-u1)*100/dt; else printf "0"
}'
printf " "
free | awk '/Mem:/ { if ($2>0) printf "%.0f", $3/$2 * 100; else printf "0" }'
]]

gears.timer {
    timeout   = 5,
    call_now  = true,
    autostart = true,
    callback  = function()
        awful.spawn.easy_async_with_shell(sysmon_cmd, function(stdout)
            local cpu, ram = stdout:match("(%d+)%s+(%d+)")
            if cpu and ram then
                sysmon_widget.markup = string.format(
                    "<span color='#7dd3fc'> CPU %s%%</span> <span color='#475569'>|</span> <span color='#a7f3d0'>RAM %s%% </span>",
                    cpu, ram
                )
            end
        end)
    end
}

-- 3. Indicateur Batterie (100% POSIX /bin/sh, affiché uniquement si batterie présente)
local bat_widget = wibox.widget {
    markup = "",
    align  = "center",
    valign = "center",
    widget = wibox.widget.textbox
}

local bat_cmd = [[
for b in /sys/class/power_supply/BAT*; do
    if [ -f "$b/capacity" ] && [ -f "$b/status" ]; then
        printf "%s %s" "$(cat "$b/capacity")" "$(cat "$b/status")"
        break
    fi
done
]]

gears.timer {
    timeout   = 30,
    call_now  = true,
    autostart = true,
    callback  = function()
        awful.spawn.easy_async_with_shell(bat_cmd, function(stdout)
            local cap, status = stdout:match("(%d+)%s+(%a+)")
            if cap then
                local icon = (status == "Charging") and "⚡" or "🔋"
                local color = (tonumber(cap) <= 20 and status ~= "Charging") and "#f87171" or "#fde047"
                bat_widget.markup = string.format("<span color='%s'>%s %s%% </span><span color='#475569'>|</span>", color, icon, cap)
            else
                bat_widget.markup = ""
            end
        end)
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
            bat_widget,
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
    awful.key({ modkey,           }, "F1",          function() awful.spawn("awesome-cheatsheet") end,
              {description = "Aide-mémoire raccourcis personnalisés", group = "Aide"}),
    awful.key({ modkey,           }, "s",           hotkeys_popup.show_help,
              {description = "Tous les raccourcis AwesomeWM", group = "Aide"}),

    -- Scratchpad & Multi-écrans
    awful.key({ modkey,           }, "twosuperior", toggle_scratchpad,
              {description = "Terminal flottant rapide (Scratchpad)", group = "Applications"}),
    awful.key({ modkey,           }, "p",           function() awful.spawn("awesome-display") end,
              {description = "Gestion des écrans (Multi-moniteur)", group = "Système"}),

    -- Navigation entre bureaux virtuels
    awful.key({ modkey,           }, "Left",   awful.tag.viewprev,
              {description = "Bureau précédent", group = "Bureaux"}),
    awful.key({ modkey,           }, "Right",  awful.tag.viewnext,
              {description = "Bureau suivant", group = "Bureaux"}),
    awful.key({ modkey,           }, "Escape", awful.tag.history.restore,
              {description = "Revenir au bureau précédent", group = "Bureaux"}),

    -- Focus fenêtres & écrans
    awful.key({ modkey,           }, "j", function () awful.client.focus.byidx( 1) end,
              {description = "Fenêtre suivante", group = "Fenêtres"}),
    awful.key({ modkey,           }, "k", function () awful.client.focus.byidx(-1) end,
              {description = "Fenêtre précédente", group = "Fenêtres"}),
    awful.key({ modkey, "Control" }, "j", function () awful.screen.focus_relative( 1) end,
              {description = "Écran suivant", group = "Écrans"}),
    awful.key({ modkey, "Control" }, "k", function () awful.screen.focus_relative(-1) end,
              {description = "Écran précédent", group = "Écrans"}),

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

    -- Touches multimédia & luminosité (PC portables)
    awful.key({ }, "XF86MonBrightnessUp",   function () awful.spawn("brightnessctl set +10%") end),
    awful.key({ }, "XF86MonBrightnessDown", function () awful.spawn("brightnessctl set 10%-") end),
    awful.key({ }, "XF86AudioRaiseVolume",  function () awful.spawn("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%+") end),
    awful.key({ }, "XF86AudioLowerVolume",  function () awful.spawn("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-") end),
    awful.key({ }, "XF86AudioMute",         function () awful.spawn("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle") end),

    -- Session, Verrouillage & Réglages
    awful.key({ modkey,           }, "x",      function () awful.spawn("awesome-powermenu") end,
              {description = "Menu d'alimentation (PowerMenu)", group = "Session"}),
    awful.key({ modkey, "Shift"   }, "l",      function () awful.spawn("awesome-lock") end,
              {description = "Verrouiller l'écran (assorti au thème)", group = "Session"}),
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

    -- Scratchpad terminal flottant centré (Win + ²)
    { rule = { instance = "scratchpad" },
      properties = {
          floating = true,
          width = 960,
          height = 560,
          placement = awful.placement.centered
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

    -- Gestion des barres de titre
    { rule_any = { type = { "normal", "dialog" } },
      properties = { titlebars_enabled = show_titlebars }
    },
}

-- Règles d'assignation automatique aux bureaux virtuels (activables via awesome-tune)
if assign_apps_to_tags then
    table.insert(awful.rules.rules, {
        rule_any = { class = { "Google-chrome", "Chromium", "Firefox", "Firefox-esr", "Brave-browser" } },
        properties = { tag = " 2 ", switchtotag = true }
    })
    table.insert(awful.rules.rules, {
        rule_any = { class = { "Thunar" } },
        properties = { tag = " 3 ", switchtotag = true }
    })
end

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

-- Démarrage automatique géré par ~/.config/awesome/autostart.sh
awful.spawn.with_shell("~/.config/awesome/autostart.sh")
