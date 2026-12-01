#!/bin/bash
. "$LP_ADDON_DIR/lib.sh"
install -d -m 755 /opt/litepanel "$NODE_ROOT"
install -d -m 700 "$APPS"
# Only the default versions now; the others install the first time an app picks them.
install_node "$(default_node)"
if [ "$LP_FAMILY" = rhel ]; then
  dnf install -y -q python3 python3-pip
else
  apt-get update -qq
  apt-get install -y -qq python3 python3-venv python3-pip >/dev/null
fi
install_python "$(default_py)" || echo "Python $(default_py) could not be installed now; it is tried again when an app needs it."
# Ruby: the distribution's Ruby now when it is offered; prebuilt versions the first time an app uses them.
case " $(ruby_versions) " in *" system "*) install_system_ruby || echo "The system Ruby could not be installed now; it is tried again when an app needs it." ;; esac
[ "$(default_ruby)" = system ] || install_ruby "$(default_ruby)" || echo "Ruby $(default_ruby) could not be installed now; it is tried again when an app needs it."
echo "Node.js offered: $(node_versions)(default $(default_node)). Python offered: $(py_versions)(default $(default_py)). Ruby offered: $(ruby_versions)(default $(default_ruby))."
