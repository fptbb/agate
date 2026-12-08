
set shell := ["bash", "-euo", "pipefail", "-c"]

spotify_app := "com.spotify.Client"

# Spotify and Spicetify manager
agate-spicetify command="help":
    #!/usr/bin/env bash
    set -Eeuo pipefail

    APP="{{ spotify_app }}"
    SPICETIFY="$HOME/.spicetify/spicetify"
    INSTALLER="https://raw.githubusercontent.com/spicetify/cli/main/install.sh"

    die() {
        echo "ERROR: $*" >&2
        exit 1
    }

    info() {
        echo
        echo "==> $*"
    }

    require_spotify() {
        flatpak info --user "$APP" >/dev/null 2>&1 ||
            die "Spotify is not installed. Run: just agate-spicetify install"
    }

    require_spicetify() {
        [[ -x "$SPICETIFY" ]] ||
            die "Spicetify is not installed. Run: just agate-spicetify install"
    }

    stop_spotify() {
        flatpak kill --user "$APP" >/dev/null 2>&1 || true
    }

    configure() {
        local deployment spotify_path prefs_path

        deployment="$(flatpak info --user --show-location "$APP")"
        spotify_path="$deployment/files/extra/share/spotify"
        prefs_path="$HOME/.var/app/$APP/config/spotify/prefs"

        [[ -d "$spotify_path/Apps" ]] ||
            die "Spotify Apps directory not found: $spotify_path/Apps"

        [[ -f "$prefs_path" ]] ||
            die "Spotify preferences not found. Launch Spotify and log in first."

        [[ -O "$spotify_path" ]] ||
            die "Spotify deployment is not owned by your user."

        info "Configuring Spotify paths"
        "$SPICETIFY" config \
            spotify_path "$spotify_path" \
            prefs_path "$prefs_path"

        info "Repairing permissions"
        chmod u+rwX "$spotify_path" "$spotify_path/Apps"
        chmod -R u+rwX "$spotify_path/Apps"
    }

    install_spicetify() {
        if [[ ! -x "$SPICETIFY" ]]; then
            info "Installing Spicetify CLI"
            curl -fsSL "$INSTALLER" | sh
        fi

        require_spicetify
    }

    case "{{ command }}" in
        install)
            command -v flatpak >/dev/null || die "Flatpak is unavailable."
            command -v curl >/dev/null || die "curl is unavailable."

            info "Adding user Flathub remote"
            flatpak remote-add --user --if-not-exists \
                flathub https://flathub.org/repo/flathub.flatpakrepo

            info "Installing Spotify for current user"
            flatpak install --user -y flathub "$APP"

            install_spicetify

            echo
            echo "Installation complete."
            echo "Launch Spotify, log in, and leave it open for at least 60 seconds."
            echo "Then run: just agate-spicetify setup"
            ;;

        setup)
            require_spotify
            install_spicetify
            stop_spotify
            configure

            info "Creating initial backup and applying Spicetify"
            "$SPICETIFY" backup apply

            echo "Setup complete."
            ;;

        fix)
            require_spotify
            require_spicetify
            stop_spotify
            configure

            info "Reapplying Spicetify"
            "$SPICETIFY" backup apply

            echo "Repair complete."
            ;;

        restore)
            require_spicetify
            stop_spotify

            info "Restoring vanilla Spotify"
            "$SPICETIFY" restore

            echo "Spotify restored."
            ;;

        status)
            echo "Spotify:"
            if flatpak info --user "$APP" >/dev/null 2>&1; then
                flatpak info --user "$APP" | rg 'Name|Version|Branch|Installation' || true
                deployment="$(flatpak info --user --show-location "$APP")"
                [[ -d "$deployment/files/extra/share/spotify/Apps" ]] &&
                    echo "Spotify files: OK" || echo "Spotify files: MISSING"
                [[ -f "$HOME/.var/app/$APP/config/spotify/prefs" ]] &&
                    echo "Preferences: OK" || echo "Preferences: MISSING"
            else
                echo "Not installed"
            fi

            echo
            echo "Spicetify:"
            if [[ -x "$SPICETIFY" ]]; then
                "$SPICETIFY" --version
                "$SPICETIFY" config spotify_path || true
                "$SPICETIFY" config prefs_path || true
            else
                echo "Not installed"
            fi
            ;;

        help|--help|-h)
            printf '%s\n' \
                'just agate-spicetify [command]' \
                '' \
                'Commands:' \
                '  install   Install user-scoped Spotify Flatpak and Spicetify' \
                '  setup     Configure paths, permissions, backup and apply' \
                '  fix       Repair paths, permissions and reapply Spicetify' \
                '  restore   Restore vanilla Spotify' \
                '  status    Inspect Spotify and Spicetify' \
                '  help      Show this help'
            ;;

        *)
            die "Unknown command: {{ command }}. Run: just agate-spicetify help"
            ;;
    esac
