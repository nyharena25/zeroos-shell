//! Zero's rigged model (a VRM file, which is glTF 2.0) as a poseable Qt Quick 3D component
//! (zeroos-spacedesk.md section 18.2, OS-255).
//!
//! Qt's `balsam` turns the model into QML, meshes and textures; this step then gives the root
//! node one pose property per driven joint, `pose_<Joint>` (Euler angles in degrees, default 0),
//! and makes each of those joints rotate by its rest rotation times that pose. The Home stage
//! animates the properties (arms down, breathing, walking). The output (about 13 MB) is generated
//! at install time and never committed (files over 5 MB, AGENTS.md).

use std::fs;
use std::io;
use std::path::{Path, PathBuf};
use std::process::Command;

/// Joints the stage drives, by the VRM humanoid names balsam writes in `objectName`.
const JOINTS: [&str; 13] = [
    "J_Bip_C_Hips",
    "J_Bip_C_Spine",
    "J_Bip_C_Chest",
    "J_Bip_C_Neck",
    "J_Bip_C_Head",
    "J_Bip_L_UpperArm",
    "J_Bip_R_UpperArm",
    "J_Bip_L_LowerArm",
    "J_Bip_R_LowerArm",
    "J_Bip_L_UpperLeg",
    "J_Bip_R_UpperLeg",
    "J_Bip_L_LowerLeg",
    "J_Bip_R_LowerLeg",
];

/// Pose property name of a joint: `J_Bip_L_UpperArm` gives `pose_L_UpperArm`.
fn prop_name(joint: &str) -> String {
    format!("pose_{}", joint.trim_start_matches("J_Bip_"))
}

/// An error of the conversion, with its message.
fn fail(msg: impl Into<String>) -> io::Error {
    io::Error::other(msg.into())
}

/// The balsam QML with pose properties on the root and posed rotations on the driven joints.
fn add_pose(qml: &str) -> io::Result<String> {
    let lines: Vec<&str> = qml.split('\n').collect();
    let root = lines
        .iter()
        .position(|l| l.trim() == "id: node")
        .ok_or_else(|| fail("root node 'id: node' not found"))?;
    let mut found: Vec<&str> = Vec::new();
    let mut out: Vec<String> = Vec::with_capacity(lines.len() + JOINTS.len() + 1);
    let mut pending: Option<&str> = None; // joint whose rotation line comes next
    for line in &lines {
        let t = line.trim();
        if let Some(name) = t
            .strip_prefix("objectName: \"")
            .and_then(|r| r.strip_suffix('"'))
            && let Some(j) = JOINTS.iter().find(|j| **j == name)
        {
            pending = Some(j);
        }
        if let (Some(joint), Some(quat)) = (pending, t.strip_prefix("rotation: Qt.quaternion("))
            && quat.ends_with(')')
            && !quat.contains("times(")
        {
            let indent = &line[..line.len() - line.trim_start().len()];
            out.push(format!(
                "{indent}rotation: Qt.quaternion({quat}.times(Quaternion.fromEulerAngles(node.{}))",
                prop_name(joint)
            ));
            found.push(joint);
            pending = None;
            continue;
        }
        out.push((*line).to_string());
    }
    let missing: Vec<&str> = JOINTS
        .iter()
        .copied()
        .filter(|j| !found.contains(j))
        .collect();
    if !missing.is_empty() {
        return Err(fail(format!("joints not found: {}", missing.join(", "))));
    }
    let mut props = vec!["    // Pose angles in degrees, added by zeroos-gen avatar".to_string()];
    props.extend(JOINTS.iter().map(|j| {
        format!(
            "    property vector3d {}: Qt.vector3d(0, 0, 0)",
            prop_name(j)
        )
    }));
    out.splice(root + 1..root + 1, props);
    Ok(out.join("\n"))
}

/// Copies a directory tree.
fn copy_tree(from: &Path, to: &Path) -> io::Result<()> {
    fs::create_dir_all(to)?;
    for entry in fs::read_dir(from)? {
        let entry = entry?;
        let target = to.join(entry.file_name());
        if entry.file_type()?.is_dir() {
            copy_tree(&entry.path(), &target)?;
        } else {
            fs::copy(entry.path(), target)?;
        }
    }
    Ok(())
}

/// A fresh, private scratch folder for one conversion.
fn scratch() -> io::Result<PathBuf> {
    let dir = std::env::temp_dir().join(format!("zeroos-gen-avatar-{}", std::process::id()));
    if dir.exists() {
        fs::remove_dir_all(&dir)?;
    }
    fs::create_dir_all(&dir)?;
    Ok(dir)
}

/// Converts `MODEL.vrm OUT_DIR [BALSAM]`; OUT_DIR receives `ZeroAvatar.qml`, `meshes/`, `maps/`.
pub fn run(args: &[String]) -> io::Result<bool> {
    let (model, out_dir) = (Path::new(&args[0]), Path::new(&args[1]));
    let balsam = args
        .get(2)
        .map(String::as_str)
        .unwrap_or("/usr/lib64/qt6/bin/balsam");
    if !model.is_file() {
        return Err(fail(format!("no model at {}", model.display())));
    }
    let tmp = scratch()?;
    let result = (|| {
        let glb = tmp.join("zeroai.glb"); // balsam picks the importer by suffix
        fs::copy(model, &glb)?;
        let conv = tmp.join("out");
        let status = Command::new(balsam)
            .arg("-o")
            .arg(&conv)
            .arg(&glb)
            .output()?;
        let generated = conv.join("Zeroai.qml");
        if !status.status.success() || !generated.is_file() {
            let err = String::from_utf8_lossy(&status.stderr);
            let tail: String = err
                .trim()
                .chars()
                .rev()
                .take(400)
                .collect::<Vec<_>>()
                .into_iter()
                .rev()
                .collect();
            return Err(fail(format!("balsam failed: {tail}")));
        }
        let qml = add_pose(&fs::read_to_string(&generated)?)?;
        fs::remove_file(&generated)?;
        fs::write(conv.join("ZeroAvatar.qml"), qml)?;
        if out_dir.exists() {
            fs::remove_dir_all(out_dir)?;
        }
        copy_tree(&conv, out_dir)
    })();
    let _ = fs::remove_dir_all(&tmp);
    result.map(|()| true)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn poses_every_joint() {
        let mut qml = String::from("import QtQuick3D\nNode {\n    id: node\n");
        for j in JOINTS {
            qml.push_str(&format!("    Node {{\n        objectName: \"{j}\"\n        rotation: Qt.quaternion(1, 0, 0, 0)\n    }}\n"));
        }
        qml.push('}');
        let posed = add_pose(&qml).expect("all joints present");
        assert!(posed.contains("property vector3d pose_L_UpperArm: Qt.vector3d(0, 0, 0)"));
        assert!(posed.contains("rotation: Qt.quaternion(1, 0, 0, 0).times(Quaternion.fromEulerAngles(node.pose_C_Head))"));
    }

    #[test]
    fn missing_joint_is_an_error() {
        assert!(add_pose("Node {\n    id: node\n}").is_err());
    }
}
