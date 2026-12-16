pragma ComponentBehavior: Bound

import qs.singletons
import qs.components
import qs.panels.notifications
import qs.utils as Utils;
import qs.animations as Anims;
import Quickshell;
import Quickshell.Widgets;
import QtQuick;
import QtQuick.Layouts;
import Quickshell.Services.Notifications;

MouseArea {
  id: root

  required property Notification n;
  readonly property real timeout: {
    const min = n.urgency === NotificationUrgency.Critical ? Conf.notifications.minimumCriticalTimeout : Conf.notifications.minimumTimeout;
    const def = n.urgency === NotificationUrgency.Critical ? Conf.notifications.defaultCriticalTimeout : Conf.notifications.defaultTimeout;
    return n.expireTimeout > 0 ? Math.max(n.expireTimeout, min) : def;
  }
  property real timeRemaining: timeout;

  property bool popup: false;
  property bool showOutline: true;

  Component.onCompleted: {
    if (!popup) {
      NotifServer.read(n.id);
    }
  }

  width: parent.width;
  height: bg.height;

  hoverEnabled: true;
  acceptedButtons: Qt.LeftButton | Qt.MiddleButton;
  preventStealing: true;

  property bool expanded: false;

  NumberAnimation on timeRemaining {
    id: progressController;
    running: root.popup;
    to: 0;
    duration: root.timeout;
    onFinished: {
      if (root.n.transient) {
        root.n.expire();
      } else {
        NotifServer.dismissed(root.n.id);
      }
    }
  }

  onContainsMouseChanged: {
    if (!popup) return
    if (containsMouse) {
      progressController.pause();
    } else {
      progressController.resume();
    }
  }

  drag.target: root;
  drag.axis: Drag.XAxis;
  drag.minimumX: root.popup ? 0 : undefined;  // If popup, only allow dragging right

  onPressed: event => {
    if (event.button === Qt.MiddleButton) n.dismiss();
  }
  onReleased: event => {
    if (event.button !== Qt.LeftButton) return;
    if (Math.abs(x) < width * (Conf.notifications.dismissThreshold / 100)) {
      x = 0;
    } else {
      x = width * (x < 0 ? -1 : 1);
      // Dismiss if popup, discard if not
      const dimissAction = popup && ! n.transient ? () => NotifServer.dismissed(n.id) : () => n.dismiss();
      Utils.Timeout.setTimeout(dimissAction, Consts.transitionLenMain);
    }
  }
  onClicked: event => {
    if (event.button !== Qt.LeftButton || !popup) return;
    if (n?.actions?.length >= 1) n?.actions[0].invoke()
  }

  Anims.NumberTransition on x {}

  OutlinedRectangle {
    id: bg;
    anchors {
      left: parent.left;
      right: parent.right;
    }

    height: content.implicitHeight + outlineSize * 2;

    color: Colors.c.bg;
    radius: Consts.br;

    Anims.NumberTransition on height {}
    clip: true;

    disableAllOutlines: !root.showOutline;

    RowLayout {
      id: content;
      spacing: 0;
      anchors {
        top: parent.content.top;
        left: parent.content.left;
        right: parent.content.right;
      }

      Button {
        id: closeButton;
        icon: "close-symbolic";
        iconSize: Consts.iconSizeSmall;

        Layout.fillHeight: true;
        implicitWidth: root.containsMouse ? Consts.iconSizeSmall + padding * 2 : 0;
        visible: implicitWidth > 0;
        Anims.NumberTransition on implicitWidth {}

        radiusValue: bg.content.topLeftRadius;

        tlRadius: true; blRadius: true;
        changeBrRadiusHover: !root.popup;

        bg: Colors.c.red;
        bgHover: Colors.c.redHover;
        bgPress: Colors.c.redPress;
        invertTextOnPress: false;
        labelColor: Colors.c.bg;

        onClicked: root.n.dismiss();
      }


      ColumnLayout {
        spacing: Consts.paddingLarge;

        Item {}  // Padding

        RowLayout {
          spacing: Consts.paddingLarge;

          Item {}  // Padding

          ColumnLayout {
            spacing: Consts.paddingMedium;

            RowLayout {
              spacing: Consts.paddingMedium;

              IconImage {
                visible: !!root.n.appIcon;
                source: !!root.n.appIcon ? Quickshell.iconPath(root.n.appIcon) : "";
                implicitSize: appName.height;
              }

              Text {
                id: appName;
                text: root.n.appName;
                color: Colors.c.fg;
                font {
                  family: Consts.fontFamMain;
                  pixelSize: Consts.fontSizeMain;
                  italic: true;
                }
                elide: Text.ElideRight
                maximumLineCount: 1;
                Layout.fillWidth: true;
              }

              Icon {
                icon: "warning-symbolic";
                size: criticalText.height;
                color: Colors.c.red;
                visible: criticalText.visible;
              }

              Text {
                id: criticalText;
                text: "Critical";
                color: Colors.c.red;
                font {
                  family: Consts.fontFamMain;
                  pixelSize: Consts.fontSizeMain;
                  bold: true;
                }
                visible: root.n.urgency === NotificationUrgency.Critical;
              }

              Button {
                visible: summary.multiline || body.multiline;
                icon: "notification-expand-symbolic";
                iconRotation: root.expanded ? 180 : 0;

                implicitHeight: appName.height;
                implicitWidth: implicitHeight;

                allRadius: true;
                padding: 2;

                onClicked: root.expanded = !root.expanded;
              }

            }

            Text {
              id: summary;
              readonly property bool multiline: implicitWidth > width;
              text: root.n.summary;
              color: Colors.c.fg;
              font {
                family: Consts.fontFamMain;
                pixelSize: Consts.fontSizeSmallLarge;
              }
              wrapMode: Text.Wrap;
              maximumLineCount: root.expanded ? 5 : 1;
              elide: Text.ElideRight;
              Layout.fillWidth: true;

              Anims.OutIn on maximumLineCount { originalValue: 1; fadeDuration: 100 }
            }

            Text {
              id: body;
              readonly property bool multiline: implicitWidth > width;
              text: root.n.body
              color: Colors.c.fg;
              font {
                family: Consts.fontFamMain;
                pixelSize: Consts.fontSizeMain;
              }
              wrapMode: Text.Wrap;
              maximumLineCount: root.expanded ? 8 : 1;
              elide: Text.ElideRight;
              Layout.fillWidth: true;

              visible: text.trim().length > 0;

              Anims.OutIn on maximumLineCount { originalValue: 1; fadeDuration: 100 }
            }

            RowLayout {
              id: actions;
              visible: root.n.actions.length > 0;
              Layout.fillWidth: true;
              spacing: Consts.spacingButtonGroup;

              Repeater {
                model: root.n?.actions;

                delegate: Button {
                  required property NotificationAction modelData;
                  required property int index;

                  Layout.fillWidth: true;

                  label: modelData.text;
                  onClicked: modelData.invoke();

                  tlRadius: index === 0;
                  blRadius: index === 0;
                  trRadius: index === root.n.actions.length - 1;
                  brRadius: index === root.n.actions.length - 1;
                  bg: Colors.c.bgLight;
                }
              }
            }

          }

          Item {}  // Padding

        }

        Item { visible: !root.popup }  // Padding if progressBar is not visible

        ProgressBar {
          id: progressBar
          visible: root.popup;
          value: root.timeRemaining / root.timeout;
          Layout.fillWidth: true;
          implicitHeight: 5;
          bg: root.n.urgency === NotificationUrgency.Critical ? Colors.c.bgRed : Colors.c.bgAccent;
          fg: root.n.urgency === NotificationUrgency.Critical ? Colors.c.red : Colors.c.accent;
          smoothing: false;

          radius: bg.content.bottomLeftRadius;
          topRightRadius: 0;
          topLeftRadius: 0;
          bottomLeftRadius: root.containsMouse ? 0 : Consts.br;
          roundedFg: false;
        }
      }
    }

  }
}
