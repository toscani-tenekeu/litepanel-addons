#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
install -d -m 755 /opt/litepanel "$RUBY_ROOT"
install -d -m 700 "$APPS"
# The distribution's Ruby now when it is offered; prebuilt versions the first time an app uses them.
case " $(ruby_versions) " in *" system "*) install_system_ruby || echo "The system Ruby could not be installed now; it is tried again when an app needs it." ;; esac
[ "$(default_ruby)" = system ] || install_ruby "$(default_ruby)" || echo "Ruby $(default_ruby) could not be installed now; it is tried again when an app needs it."
adopt_old_apps
sync_path
echo "Ruby offered: $(ruby_versions)(default $(default_ruby))."
