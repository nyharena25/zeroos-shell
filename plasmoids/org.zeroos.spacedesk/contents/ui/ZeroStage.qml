// Zero's stage on Home (zeroos-spacedesk.md section 18.2, OS-255): a Qt Quick 3D floor with a
// perspective grid and a horizon glow, and Zero's own rigged body converted from zeroai.vrm by
// `zeroos-gen avatar` (tools/zeroos-gen) at install time. She stands with her arms down, breathes, follows the
// pointer with her head, walks where the floor is clicked, roams on her own and turns to face where
// she goes. Without the converted model she is drawn as her full-body image, which walks the same
// way. The view renders only while `active` is true (Home shown).
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick3D
import QtCore
import org.kde.kirigami as Kirigami

Item {
    id: stage

    /** True while Home is shown; the 3D view and the motion stop otherwise. */
    property bool active: true
    /** Zero picks a new spot on her own every 8 to 15 s. */
    property bool roam: true
    /** Half size. */
    property bool mini: false
    /** "Standing by" or "Walking", for the control strip. */
    readonly property string stateText: walking ? i18n("Walking") : i18n("Standing by")
    /** True while she walks to `target`. */
    property bool walking: false
    /** Floor point she walks to (scene units, metres; y is 0). */
    property vector3d target: Qt.vector3d(1.2, 0, 0)
    /** Walk cycle phase, radians. */
    property real phase: 0
    /** Seconds since the stage started; drives breathing. */
    property real clock: 0
    /** Head turn towards the pointer, degrees. */
    property real lookYaw: 0
    /** Floor limits she may walk in, metres: left and right, nearest and farthest. */
    readonly property real floorX: 3.2
    readonly property real floorNear: 1.6
    readonly property real floorFar: -2.4
    /** Where the converted model is installed (install.sh, OS-255). */
    readonly property url avatarUrl: StandardPaths.writableLocation(StandardPaths.GenericDataLocation) + "/zeroos/avatar/ZeroAvatar.qml"
    /** True when the 3D body loaded; false shows the flat image. */
    readonly property bool hasBody: avatar.status === Loader3D.Ready

    /** Makes her walk to a floor point, clamped to the floor. */
    function walkTo(x, z) {
        stage.target = Qt.vector3d(Math.max(-floorX, Math.min(floorX, x)), 0, Math.max(floorFar, Math.min(floorNear, z)));
        stage.walking = true;
        roamTimer.restart();
        console.log("zeroos-spacedesk: Zero walks to " + stage.target.x.toFixed(2) + " " + stage.target.z.toFixed(2));
    }

    /** Makes her walk to the floor under a point of the stage in pixels (for the spotlight). */
    function walkUnder(px) {
        const hit = view.pick(px, stage.height * 0.62);
        if (hit.objectHit === floor) {
            walkTo(hit.scenePosition.x, hit.scenePosition.z);
        } else {
            walkTo((px / stage.width - 0.5) * floorX * 2, 0.6);
        }
    }

    /** Back to the middle of the floor, facing the owner. */
    function center() {
        walkTo(0, 0.2);
    }

    /** Pose angles for the current phase: arms down, breathing, and the walk cycle while walking. */
    function applyPose(body) {
        if (!body) {
            return;
        }
        const s = Math.sin(stage.phase), c = Math.cos(stage.phase);
        const w = stage.walking ? 1 : 0;
        const breath = Math.sin(stage.clock * 1.7);
        body.pose_L_UpperArm = Qt.vector3d(-72 + breath * 1.5, w * 14 * s, 0);
        body.pose_R_UpperArm = Qt.vector3d(-72 + breath * 1.5, -w * 14 * s, 0);
        body.pose_L_UpperLeg = Qt.vector3d(w * 24 * s, 0, 0);
        body.pose_R_UpperLeg = Qt.vector3d(-w * 24 * s, 0, 0);
        body.pose_L_LowerLeg = Qt.vector3d(-w * 34 * Math.max(0, c), 0, 0);
        body.pose_R_LowerLeg = Qt.vector3d(-w * 34 * Math.max(0, -c), 0, 0);
        body.pose_C_Chest = Qt.vector3d(breath * 1.2, 0, 0);
        body.pose_C_Spine = Qt.vector3d(w * 3, w * 4 * s, 0);
        body.pose_C_Head = Qt.vector3d(0, stage.walking ? 0 : stage.lookYaw, 0);
    }

    // Horizon glow behind the floor.
    Rectangle {
        anchors { left: parent.left; right: parent.right }
        y: parent.height * 0.30
        height: parent.height * 0.22
        visible: stage.active
        gradient: Gradient {
            GradientStop { position: 0.0; color: "transparent" }
            GradientStop { position: 0.55; color: Qt.alpha(Kirigami.Theme.highlightColor, 0.18) }
            GradientStop { position: 1.0; color: "transparent" }
        }
    }

    View3D {
        id: view
        anchors.fill: parent
        visible: stage.active
        camera: cam
        environment: SceneEnvironment {
            backgroundMode: SceneEnvironment.Transparent
            antialiasingMode: SceneEnvironment.MSAA
            antialiasingQuality: SceneEnvironment.Medium
        }

        PerspectiveCamera {
            id: cam
            position: Qt.vector3d(0, 1.7, 6.2)
            eulerRotation.x: -11
            fieldOfView: 38
            clipNear: 0.1
        }
        DirectionalLight { eulerRotation.x: -35; eulerRotation.y: -25; brightness: 1.4 }
        DirectionalLight { eulerRotation.x: -10; eulerRotation.y: 160; brightness: 0.35; color: Kirigami.Theme.highlightColor }
        PointLight { position: Qt.vector3d(0, 4, 4); brightness: 0.4 }

        // Floor: a large plane with a tiled grid texture drawn by the canvas below.
        Model {
            id: floor
            source: "#Rectangle"
            pickable: true
            eulerRotation.x: -90
            scale: Qt.vector3d(0.14, 0.14, 1)   // #Rectangle is 100 x 100 units: 14 x 14 m
            materials: PrincipledMaterial {
                lighting: PrincipledMaterial.NoLighting
                alphaMode: PrincipledMaterial.Blend
                baseColorMap: Texture {
                    sourceItem: gridCanvas
                    tilingModeHorizontal: Texture.Repeat
                    tilingModeVertical: Texture.Repeat
                    scaleU: 14
                    scaleV: 14
                }
            }
        }

        Node {
            id: zero
            position: Qt.vector3d(1.2, 0, 0)
            scale: stage.mini ? Qt.vector3d(0.5, 0.5, 0.5) : Qt.vector3d(1, 1, 1)
            Behavior on scale { Vector3dAnimation { duration: 400; easing.type: Easing.OutCubic } }
            Loader3D {
                id: avatar
                source: stage.avatarUrl
                onStatusChanged: console.log("zeroos-spacedesk: Zero's body " + (status === Loader3D.Ready ? "3d" : status === Loader3D.Error ? "image" : "loading"))
            }
        }
    }

    // One grid cell, tiled by the floor: faint accent lines on a dark, see-through ground.
    Canvas {
        id: gridCanvas
        width: 64; height: 64
        visible: false
        onPaint: {
            const ctx = getContext("2d");
            ctx.clearRect(0, 0, width, height);
            ctx.fillStyle = Qt.rgba(0.05, 0.05, 0.09, 0.25);
            ctx.fillRect(0, 0, width, height);
            ctx.strokeStyle = Qt.alpha(Kirigami.Theme.highlightColor, 0.28);
            ctx.lineWidth = 1;
            ctx.strokeRect(0.5, 0.5, width - 1, height - 1);
        }
        Component.onCompleted: requestPaint()
    }

    // Without the converted model: her full-body image, standing where her body would be.
    Image {
        id: flatBody
        visible: stage.active && avatar.status === Loader3D.Error
        source: Qt.resolvedUrl("../images/zero-fullbody.png")
        fillMode: Image.PreserveAspectFit
        /** Screen point of her feet and of the top of her head. */
        readonly property vector3d feet: visible ? view.mapFrom3DScene(zero.scenePosition) : Qt.vector3d(0, 0, 0)
        readonly property vector3d headPt: visible ? view.mapFrom3DScene(zero.scenePosition.plus(Qt.vector3d(0, 1.6 * zero.scale.y, 0))) : Qt.vector3d(0, 0, 0)
        height: Math.max(40, feet.y - headPt.y) * 1.08
        width: height * 2 / 3
        x: feet.x - width / 2
        y: feet.y - height + (stage.walking ? Math.abs(Math.sin(stage.phase)) * -4 : 0)
        transform: Scale { origin.x: flatBody.width / 2; origin.y: flatBody.height; yScale: 1 + Math.sin(stage.clock * 1.7) * 0.006 }
    }

    // Click ripple on the floor.
    Rectangle {
        id: ripple
        width: 40; height: 14; radius: 7
        color: "transparent"
        border.color: Kirigami.Theme.highlightColor
        border.width: 2
        opacity: 0
        ParallelAnimation {
            id: rippleAnim
            NumberAnimation { target: ripple; property: "scale"; from: 0.4; to: 2.2; duration: 600; easing.type: Easing.OutCubic }
            NumberAnimation { target: ripple; property: "opacity"; from: 0.9; to: 0; duration: 600 }
        }
    }

    TapHandler {
        enabled: stage.active
        onTapped: (point) => {
            const hit = view.pick(point.position.x, point.position.y);
            if (hit.objectHit !== floor) {
                return;
            }
            ripple.x = point.position.x - ripple.width / 2;
            ripple.y = point.position.y - ripple.height / 2;
            rippleAnim.restart();
            stage.walkTo(hit.scenePosition.x, hit.scenePosition.z);
        }
    }
    HoverHandler {
        enabled: stage.active
        onPointChanged: {
            const feet = view.mapFrom3DScene(zero.scenePosition);
            stage.lookYaw = Math.max(-35, Math.min(35, (point.position.x - feet.x) / stage.width * 90));
        }
    }

    // Motion: walking towards the target, facing it, and the pose every frame.
    FrameAnimation {
        running: stage.active
        onTriggered: {
            const dt = Math.min(0.05, frameTime);
            stage.clock += dt;
            if (stage.walking) {
                const p = zero.position;
                const dx = stage.target.x - p.x, dz = stage.target.z - p.z;
                const dist = Math.sqrt(dx * dx + dz * dz);
                const speed = 0.85 * (stage.mini ? 0.6 : 1);
                if (dist < 0.03) {
                    stage.walking = false;
                } else {
                    const step = Math.min(dist, speed * dt);
                    zero.position = Qt.vector3d(p.x + dx / dist * step, 0, p.z + dz / dist * step);
                    const want = Math.atan2(dx, dz) * 180 / Math.PI;
                    const diff = ((want - zero.eulerRotation.y + 540) % 360) - 180;
                    zero.eulerRotation.y += diff * Math.min(1, dt * 8);
                    stage.phase += dt * 7.5 * (stage.mini ? 1.3 : 1);
                }
            } else {
                // Turn back towards the owner when standing.
                zero.eulerRotation.y += (((0 - zero.eulerRotation.y + 540) % 360) - 180) * Math.min(1, dt * 2);
            }
            avatar.y = stage.walking ? Math.abs(Math.sin(stage.phase)) * 0.025 : 0;   // a slight bob
            stage.applyPose(avatar.item);
        }
    }

    Timer {
        id: roamTimer
        interval: 8000 + Math.random() * 7000
        running: stage.active && stage.roam
        repeat: true
        onTriggered: {
            interval = 8000 + Math.random() * 7000;
            stage.walkTo((Math.random() * 2 - 1) * stage.floorX * 0.8,
                         stage.floorFar * 0.6 + Math.random() * (stage.floorNear - stage.floorFar * 0.6));
        }
    }
}
