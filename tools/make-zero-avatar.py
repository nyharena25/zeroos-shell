#!/usr/bin/env python3
"""Convert Zero's rigged model (a VRM file, which is glTF 2.0) into a poseable Qt Quick 3D component.

zeroos-spacedesk.md section 18.2 (Home version 3, OS-255): Qt's `balsam` turns the model into QML,
meshes and textures; this tool then gives the root node one pose property per driven joint,
`pose_<Joint>` (Euler angles in degrees, default 0), and makes each of those joints rotate by its
rest rotation times that pose. The spacedesk stage animates the properties (arms down, breathing,
walking). The output (about 13 MB) is generated at install time and never committed (files over
5 MB, AGENTS.md).

Usage:
    make-zero-avatar.py MODEL.vrm OUT_DIR [BALSAM]

BALSAM defaults to /usr/lib64/qt6/bin/balsam. OUT_DIR receives ZeroAvatar.qml, meshes/ and maps/.
Exit status 0 on success, 1 when a step fails (the message says which).
"""
import os
import re
import shutil
import subprocess
import sys
import tempfile

# Joints the stage drives (VRM humanoid names as balsam writes them in objectName).
JOINTS = [
    "J_Bip_C_Hips", "J_Bip_C_Spine", "J_Bip_C_Chest", "J_Bip_C_Neck", "J_Bip_C_Head",
    "J_Bip_L_UpperArm", "J_Bip_R_UpperArm", "J_Bip_L_LowerArm", "J_Bip_R_LowerArm",
    "J_Bip_L_UpperLeg", "J_Bip_R_UpperLeg", "J_Bip_L_LowerLeg", "J_Bip_R_LowerLeg",
]


def prop_name(joint):
    """Pose property name for a joint: J_Bip_L_UpperArm -> pose_L_UpperArm."""
    return "pose_" + joint.replace("J_Bip_", "")


def add_pose(qml):
    """Return the balsam QML with pose properties on the root and posed rotations on the joints.

    Raises ValueError when the root node or a joint is not where balsam puts it.
    """
    lines = qml.split("\n")
    root = next((i for i, line in enumerate(lines) if line.strip() == "id: node"), None)
    if root is None:
        raise ValueError("root node 'id: node' not found")
    props = ["    property vector3d %s: Qt.vector3d(0, 0, 0)" % prop_name(j) for j in JOINTS]
    found = set()
    out = []
    pending = None   # joint whose rotation line comes next
    for line in lines:
        m = re.match(r'\s*objectName: "(J_Bip_[A-Za-z_]+)"\s*$', line)
        if m and m.group(1) in JOINTS:
            pending = m.group(1)
        r = re.match(r'(\s*)rotation: (Qt\.quaternion\([^)]*\))\s*$', line)
        if pending and r:
            line = "%srotation: %s.times(Quaternion.fromEulerAngles(node.%s))" % (
                r.group(1), r.group(2), prop_name(pending))
            found.add(pending)
            pending = None
        out.append(line)
    missing = [j for j in JOINTS if j not in found]
    if missing:
        raise ValueError("joints not found: " + ", ".join(missing))
    out[root + 1:root + 1] = ["    // Pose angles in degrees, added by tools/make-zero-avatar.py"] + props
    return "\n".join(out)


def main(argv):
    """Run balsam on the model, add the pose properties, write OUT_DIR/ZeroAvatar.qml."""
    if len(argv) < 3:
        print(__doc__)
        return 1
    model, out_dir = argv[1], argv[2]
    balsam = argv[3] if len(argv) > 3 else "/usr/lib64/qt6/bin/balsam"
    if not os.path.isfile(model):
        print("make-zero-avatar: no model at %s" % model, file=sys.stderr)
        return 1
    with tempfile.TemporaryDirectory() as tmp:
        glb = os.path.join(tmp, "zeroai.glb")   # balsam picks the importer by suffix
        shutil.copyfile(model, glb)
        conv = os.path.join(tmp, "out")
        result = subprocess.run([balsam, "-o", conv, glb], capture_output=True, text=True, check=False)
        generated = os.path.join(conv, "Zeroai.qml")
        if result.returncode != 0 or not os.path.isfile(generated):
            print("make-zero-avatar: balsam failed: %s" % result.stderr.strip()[-400:], file=sys.stderr)
            return 1
        with open(generated, encoding="utf-8") as f:
            try:
                qml = add_pose(f.read())
            except ValueError as err:
                print("make-zero-avatar: %s" % err, file=sys.stderr)
                return 1
        os.remove(generated)
        with open(os.path.join(conv, "ZeroAvatar.qml"), "w", encoding="utf-8") as f:
            f.write(qml)
        if os.path.isdir(out_dir):
            shutil.rmtree(out_dir)
        shutil.copytree(conv, out_dir)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
