use cxx_qt::CxxQtType;
use cxx_qt_lib::{QByteArray, QHash, QHashPair_i32_QByteArray, QModelIndex, QString, QVariant};
use ghostty_core::instances::InstanceManager;
use ghostty_core::launcher::LauncherManager;
use ghostty_core::models::Instance;
use std::pin::Pin;

fn extract_resolution(inst: Option<&Instance>) -> (i32, i32, bool) {
    let Some(res) = inst.and_then(|i| i.resolution.as_ref()) else {
        return (854, 480, false);
    };
    let w = res.get("width").and_then(|v| v.as_i64()).unwrap_or(854) as i32;
    let h = res.get("height").and_then(|v| v.as_i64()).unwrap_or(480) as i32;
    let f = res
        .get("fullscreen")
        .and_then(|v| v.as_bool())
        .unwrap_or(false);
    (w, h, f)
}

fn extract_server(inst: Option<&Instance>) -> &str {
    inst.and_then(|i| i.server_auto_connect.as_ref())
        .and_then(|v| v.as_str())
        .unwrap_or("")
}

pub(crate) fn compute_filtered_indices(items: &[Instance], query: &str, group: &str) -> Vec<usize> {
    let q = query.trim().to_ascii_lowercase();
    let g = group.trim();
    let mut out = Vec::with_capacity(items.len());
    for (idx, it) in items.iter().enumerate() {
        if !q.is_empty() {
            let matched = it.name.to_ascii_lowercase().contains(&q)
                || it.mc_version.to_ascii_lowercase().contains(&q)
                || it.loader.to_ascii_lowercase().contains(&q);
            if !matched {
                continue;
            }
        }
        if g == "favorites" && !it.favorite {
            continue;
        }
        if g == "vanilla" && !it.loader.eq_ignore_ascii_case("vanilla") {
            continue;
        }
        if g == "modpacks" && it.loader.eq_ignore_ascii_case("vanilla") {
            continue;
        }
        if let Some(target_g) = g.strip_prefix("group:") {
            if it.group.as_deref().unwrap_or("") != target_g {
                continue;
            }
        }
        out.push(idx);
    }
    out
}

pub(crate) fn move_item_in_vec(items: &mut Vec<Instance>, src_id: &str, dst_id: &str) -> bool {
    let Some(src_idx) = items.iter().position(|i| i.id == src_id) else {
        return false;
    };
    let Some(dst_idx) = items.iter().position(|i| i.id == dst_id) else {
        return false;
    };
    if src_idx == dst_idx {
        return false;
    }
    let moved = items.remove(src_idx);
    items.insert(dst_idx, moved);
    true
}

#[cxx_qt::bridge]
pub mod qobject {
    unsafe extern "C++" {
        include!(<QtCore/QAbstractListModel>);
        type QAbstractListModel;

        include!("cxx-qt-lib/qbytearray.h");
        type QByteArray = cxx_qt_lib::QByteArray;
        include!("cxx-qt-lib/qstring.h");
        type QString = cxx_qt_lib::QString;
        include!("cxx-qt-lib/qvariant.h");
        type QVariant = cxx_qt_lib::QVariant;
        include!("cxx-qt-lib/qmodelindex.h");
        type QModelIndex = cxx_qt_lib::QModelIndex;
        include!("cxx-qt-lib/qhash.h");
        type QHash_i32_QByteArray = cxx_qt_lib::QHash<cxx_qt_lib::QHashPair_i32_QByteArray>;
    }

    unsafe extern "RustQt" {
        #[qobject]
        #[qml_element]
        #[base = QAbstractListModel]
        #[qproperty(i32, count)]
        #[qproperty(i32, filtered_count)]
        #[qproperty(QString, filter_query)]
        #[qproperty(QString, filter_group)]
        #[qproperty(QString, selected_id)]
        #[qproperty(QString, selected_name)]
        #[qproperty(QString, selected_version)]
        #[qproperty(QString, selected_loader)]
        #[qproperty(QString, selected_icon)]
        #[qproperty(QString, selected_group)]
        #[qproperty(bool, selected_favorite)]
        #[qproperty(i32, selected_ram_mb)]
        #[qproperty(i32, selected_min_ram_mb)]
        #[qproperty(i32, selected_playtime)]
        #[qproperty(QString, selected_java_path)]
        #[qproperty(QString, selected_jvm_args)]
        #[qproperty(QString, selected_pre_launch)]
        #[qproperty(QString, selected_post_exit)]
        #[qproperty(QString, selected_server)]
        #[qproperty(i32, selected_res_width)]
        #[qproperty(i32, selected_res_height)]
        #[qproperty(bool, selected_fullscreen)]
        #[qproperty(QString, selected_json)]
        #[qproperty(QString, all_instances_json)]
        type InstancesModel = super::InstancesModelRust;

        #[qinvokable]
        fn reload(self: Pin<&mut InstancesModel>);

        #[qinvokable]
        fn set_filter(self: Pin<&mut InstancesModel>, query: &QString, group: &QString);

        #[qinvokable]
        fn id_at_row(self: &InstancesModel, row: i32) -> QString;

        #[qinvokable]
        fn select_by_id(self: Pin<&mut InstancesModel>, id: &QString);

        #[qinvokable]
        fn toggle_favorite_by_id(self: Pin<&mut InstancesModel>, id: &QString);

        #[qinvokable]
        fn assign_group_by_id(self: Pin<&mut InstancesModel>, id: &QString, group_name: &QString);

        #[qinvokable]
        fn rename_group_all(
            self: Pin<&mut InstancesModel>,
            old_group: &QString,
            new_group: &QString,
        );

        #[qinvokable]
        fn delete_group_all(self: Pin<&mut InstancesModel>, group_name: &QString);

        #[qinvokable]
        fn move_instance_to(self: Pin<&mut InstancesModel>, from_id: &QString, to_id: &QString);

        #[cxx_override]
        #[rust_name = "row_count"]
        fn rowCount(self: &InstancesModel, parent: &QModelIndex) -> i32;

        #[cxx_override]
        fn data(self: &InstancesModel, index: &QModelIndex, role: i32) -> QVariant;

        #[cxx_override]
        #[rust_name = "role_names"]
        fn roleNames(self: &InstancesModel) -> QHash_i32_QByteArray;

        #[inherit]
        #[rust_name = "begin_reset_model"]
        fn beginResetModel(self: Pin<&mut InstancesModel>);

        #[inherit]
        #[rust_name = "end_reset_model"]
        fn endResetModel(self: Pin<&mut InstancesModel>);

        #[inherit]
        #[rust_name = "begin_move_rows"]
        fn beginMoveRows(
            self: Pin<&mut InstancesModel>,
            source_parent: &QModelIndex,
            source_first: i32,
            source_last: i32,
            destination_parent: &QModelIndex,
            destination_child: i32,
        ) -> bool;

        #[inherit]
        #[rust_name = "end_move_rows"]
        fn endMoveRows(self: Pin<&mut InstancesModel>);
    }
}

pub struct InstancesModelRust {
    count: i32,
    filtered_count: i32,
    filter_query: QString,
    filter_group: QString,
    selected_id: QString,
    selected_name: QString,
    selected_version: QString,
    selected_loader: QString,
    selected_icon: QString,
    selected_group: QString,
    selected_favorite: bool,
    selected_ram_mb: i32,
    selected_min_ram_mb: i32,
    selected_playtime: i32,
    selected_java_path: QString,
    selected_jvm_args: QString,
    selected_pre_launch: QString,
    selected_post_exit: QString,
    selected_server: QString,
    selected_res_width: i32,
    selected_res_height: i32,
    selected_fullscreen: bool,
    selected_json: QString,
    all_instances_json: QString,
    items: Vec<Instance>,
    filtered_indices: Vec<usize>,
}

impl Default for InstancesModelRust {
    fn default() -> Self {
        let items = LauncherManager::load_instances().unwrap_or_default();
        let filtered_indices = compute_filtered_indices(&items, "", "all");
        let first = items.first().cloned();
        let all_json = serde_json::to_string(&items).unwrap_or_else(|_| "[]".to_string());
        let sel_json = first
            .as_ref()
            .and_then(|i| serde_json::to_string(i).ok())
            .unwrap_or_else(|| "null".to_string());
        let (res_w, res_h, full) = extract_resolution(first.as_ref());

        Self {
            count: items.len() as i32,
            filtered_count: filtered_indices.len() as i32,
            filter_query: QString::from(""),
            filter_group: QString::from("all"),
            selected_id: QString::from(first.as_ref().map(|i| i.id.as_str()).unwrap_or("")),
            selected_name: QString::from(first.as_ref().map(|i| i.name.as_str()).unwrap_or("")),
            selected_version: QString::from(
                first.as_ref().map(|i| i.mc_version.as_str()).unwrap_or(""),
            ),
            selected_loader: QString::from(first.as_ref().map(|i| i.loader.as_str()).unwrap_or("")),
            selected_icon: QString::from(
                first
                    .as_ref()
                    .and_then(|i| i.icon.as_deref())
                    .unwrap_or("minecraft"),
            ),
            selected_group: QString::from(
                first
                    .as_ref()
                    .and_then(|i| i.group.as_deref())
                    .unwrap_or(""),
            ),
            selected_favorite: first.as_ref().map(|i| i.favorite).unwrap_or(false),
            selected_ram_mb: first.as_ref().and_then(|i| i.max_ram_mb).unwrap_or(4096) as i32,
            selected_min_ram_mb: first.as_ref().and_then(|i| i.min_ram_mb).unwrap_or(1024) as i32,
            selected_playtime: first
                .as_ref()
                .map(|i| i.play_time_minutes as i32)
                .unwrap_or(0),
            selected_java_path: QString::from(
                first.as_ref().map(|i| i.java_path.as_str()).unwrap_or(""),
            ),
            selected_jvm_args: QString::from(
                first
                    .as_ref()
                    .map(|i| i.custom_jvm_args.as_str())
                    .unwrap_or(""),
            ),
            selected_pre_launch: QString::from(
                first
                    .as_ref()
                    .and_then(|i| i.pre_launch_hook.as_deref())
                    .unwrap_or(""),
            ),
            selected_post_exit: QString::from(
                first
                    .as_ref()
                    .and_then(|i| i.post_exit_command.as_deref())
                    .unwrap_or(""),
            ),
            selected_server: QString::from(extract_server(first.as_ref())),
            selected_res_width: res_w,
            selected_res_height: res_h,
            selected_fullscreen: full,
            selected_json: QString::from(&sel_json),
            all_instances_json: QString::from(&all_json),
            items,
            filtered_indices,
        }
    }
}

impl qobject::InstancesModel {
    fn sync_selected(mut self: Pin<&mut Self>, target: Option<&Instance>) {
        if let Some(inst) = target.cloned() {
            let (res_w, res_h, full) = extract_resolution(Some(&inst));
            let sel_json = serde_json::to_string(&inst).unwrap_or_else(|_| "null".to_string());
            self.as_mut().set_selected_id(QString::from(&inst.id));
            self.as_mut().set_selected_name(QString::from(&inst.name));
            self.as_mut()
                .set_selected_version(QString::from(&inst.mc_version));
            self.as_mut()
                .set_selected_loader(QString::from(&inst.loader));
            self.as_mut()
                .set_selected_icon(QString::from(inst.icon.as_deref().unwrap_or("minecraft")));
            self.as_mut()
                .set_selected_group(QString::from(inst.group.as_deref().unwrap_or("")));
            self.as_mut().set_selected_favorite(inst.favorite);
            self.as_mut()
                .set_selected_ram_mb(inst.max_ram_mb.unwrap_or(4096) as i32);
            self.as_mut()
                .set_selected_min_ram_mb(inst.min_ram_mb.unwrap_or(1024) as i32);
            self.as_mut()
                .set_selected_playtime(inst.play_time_minutes as i32);
            self.as_mut()
                .set_selected_java_path(QString::from(&inst.java_path));
            self.as_mut()
                .set_selected_jvm_args(QString::from(&inst.custom_jvm_args));
            self.as_mut().set_selected_pre_launch(QString::from(
                inst.pre_launch_hook.as_deref().unwrap_or(""),
            ));
            self.as_mut().set_selected_post_exit(QString::from(
                inst.post_exit_command.as_deref().unwrap_or(""),
            ));
            self.as_mut()
                .set_selected_server(QString::from(extract_server(Some(&inst))));
            self.as_mut().set_selected_res_width(res_w);
            self.as_mut().set_selected_res_height(res_h);
            self.as_mut().set_selected_fullscreen(full);
            self.as_mut().set_selected_json(QString::from(&sel_json));
        } else {
            self.as_mut().set_selected_id(QString::from(""));
            self.as_mut().set_selected_name(QString::from(""));
            self.as_mut().set_selected_version(QString::from(""));
            self.as_mut().set_selected_loader(QString::from(""));
            self.as_mut().set_selected_icon(QString::from("minecraft"));
            self.as_mut().set_selected_group(QString::from(""));
            self.as_mut().set_selected_favorite(false);
            self.as_mut().set_selected_ram_mb(4096);
            self.as_mut().set_selected_min_ram_mb(1024);
            self.as_mut().set_selected_playtime(0);
            self.as_mut().set_selected_java_path(QString::from(""));
            self.as_mut().set_selected_jvm_args(QString::from(""));
            self.as_mut().set_selected_pre_launch(QString::from(""));
            self.as_mut().set_selected_post_exit(QString::from(""));
            self.as_mut().set_selected_server(QString::from(""));
            self.as_mut().set_selected_res_width(854);
            self.as_mut().set_selected_res_height(480);
            self.as_mut().set_selected_fullscreen(false);
            self.as_mut().set_selected_json(QString::from("null"));
        }
    }

    pub fn reload(mut self: Pin<&mut Self>) {
        self.as_mut().begin_reset_model();
        let items = LauncherManager::load_instances().unwrap_or_default();
        let q = self.filter_query().to_string();
        let g = self.filter_group().to_string();
        let filtered = compute_filtered_indices(&items, &q, &g);
        let current_selected = self.selected_id().to_string();
        let selected = items
            .iter()
            .find(|i| i.id == current_selected)
            .or_else(|| items.first())
            .cloned();
        let all_json = serde_json::to_string(&items).unwrap_or_else(|_| "[]".to_string());

        self.as_mut().rust_mut().items = items;
        self.as_mut().rust_mut().filtered_indices = filtered;
        let len = self.rust().items.len() as i32;
        let flen = self.rust().filtered_indices.len() as i32;
        self.as_mut().set_count(len);
        self.as_mut().set_filtered_count(flen);
        self.as_mut()
            .set_all_instances_json(QString::from(&all_json));
        self.as_mut().sync_selected(selected.as_ref());
        self.as_mut().end_reset_model();
    }

    pub fn set_filter(mut self: Pin<&mut Self>, query: &QString, group: &QString) {
        let q = query.to_string();
        let g = group.to_string();
        if self.filter_query().to_string() == q && self.filter_group().to_string() == g {
            return;
        }
        self.as_mut().begin_reset_model();
        self.as_mut().set_filter_query(query.clone());
        self.as_mut().set_filter_group(group.clone());
        let filtered = compute_filtered_indices(&self.rust().items, &q, &g);
        self.as_mut().rust_mut().filtered_indices = filtered;
        let flen = self.rust().filtered_indices.len() as i32;
        self.as_mut().set_filtered_count(flen);
        self.as_mut().end_reset_model();
    }

    pub fn id_at_row(&self, row: i32) -> QString {
        if row < 0 || (row as usize) >= self.rust().filtered_indices.len() {
            return QString::from("");
        }
        let item_idx = self.rust().filtered_indices[row as usize];
        QString::from(&self.rust().items[item_idx].id)
    }

    pub fn select_by_id(mut self: Pin<&mut Self>, id: &QString) {
        let target_id = id.to_string();
        let found = self
            .rust()
            .items
            .iter()
            .find(|i| i.id == target_id)
            .cloned();
        if found.is_some() {
            self.as_mut().sync_selected(found.as_ref());
        }
    }

    pub fn toggle_favorite_by_id(self: Pin<&mut Self>, id: &QString) {
        let target_id = id.to_string();
        if let Some(mut item) = self
            .rust()
            .items
            .iter()
            .find(|i| i.id == target_id)
            .cloned()
        {
            item.favorite = !item.favorite;
            let _ = InstanceManager::update_instance(item);
            self.reload();
        }
    }

    pub fn assign_group_by_id(self: Pin<&mut Self>, id: &QString, group_name: &QString) {
        let target_id = id.to_string();
        let g = group_name.to_string().trim().to_string();
        if let Some(mut item) = self
            .rust()
            .items
            .iter()
            .find(|i| i.id == target_id)
            .cloned()
        {
            item.group = if g.is_empty() { None } else { Some(g) };
            let _ = InstanceManager::update_instance(item);
            self.reload();
        }
    }

    pub fn rename_group_all(self: Pin<&mut Self>, old_group: &QString, new_group: &QString) {
        let old_g = old_group.to_string();
        let new_g = new_group.to_string().trim().to_string();
        if old_g.is_empty() || new_g.is_empty() {
            return;
        }
        let items = self.rust().items.clone();
        for mut inst in items {
            if inst.group.as_deref() == Some(old_g.as_str()) {
                inst.group = Some(new_g.clone());
                let _ = InstanceManager::update_instance(inst);
            }
        }
        self.reload();
    }

    pub fn delete_group_all(self: Pin<&mut Self>, group_name: &QString) {
        let g = group_name.to_string();
        let items = self.rust().items.clone();
        for mut inst in items {
            if inst.group.as_deref() == Some(g.as_str()) {
                inst.group = None;
                let _ = InstanceManager::update_instance(inst);
            }
        }
        self.reload();
    }

    pub fn move_instance_to(mut self: Pin<&mut Self>, from_id: &QString, to_id: &QString) {
        let src = from_id.to_string();
        let dst = to_id.to_string();
        if src.is_empty() || dst.is_empty() || src == dst {
            return;
        }

        let vis_src = self
            .rust()
            .filtered_indices
            .iter()
            .position(|&idx| self.rust().items.get(idx).is_some_and(|i| i.id == src));
        let vis_dst = self
            .rust()
            .filtered_indices
            .iter()
            .position(|&idx| self.rust().items.get(idx).is_some_and(|i| i.id == dst));

        let (Some(vs), Some(vd)) = (vis_src, vis_dst) else {
            return;
        };
        if vs == vd {
            return;
        }

        let dest_child = if vd > vs { vd + 1 } else { vd };
        let parent = QModelIndex::default();
        if !self
            .as_mut()
            .begin_move_rows(&parent, vs as i32, vs as i32, &parent, dest_child as i32)
        {
            return;
        }

        let mut items = self.rust().items.clone();
        if move_item_in_vec(&mut items, &src, &dst) {
            let _ = LauncherManager::save_instances(&items);
            let q = self.filter_query().to_string();
            let g = self.filter_group().to_string();
            let filtered = compute_filtered_indices(&items, &q, &g);
            let all_json = serde_json::to_string(&items).unwrap_or_else(|_| "[]".to_string());
            self.as_mut().rust_mut().items = items;
            self.as_mut().rust_mut().filtered_indices = filtered;
            self.as_mut().end_move_rows();
            self.as_mut()
                .set_all_instances_json(QString::from(&all_json));
        } else {
            self.as_mut().end_move_rows();
        }
    }

    pub fn row_count(&self, _parent: &QModelIndex) -> i32 {
        self.rust().filtered_indices.len() as i32
    }

    pub fn data(&self, index: &QModelIndex, role: i32) -> QVariant {
        let row = index.row();
        if row < 0 || (row as usize) >= self.rust().filtered_indices.len() {
            return QVariant::default();
        }
        let item_idx = self.rust().filtered_indices[row as usize];
        let item = &self.rust().items[item_idx];
        match role {
            256 => QVariant::from(&QString::from(&item.id)),
            257 => QVariant::from(&QString::from(&item.name)),
            258 => QVariant::from(&QString::from(&item.mc_version)),
            259 => QVariant::from(&QString::from(&item.loader)),
            260 => QVariant::from(&QString::from(item.loader_version.as_deref().unwrap_or(""))),
            261 => QVariant::from(&QString::from(item.icon.as_deref().unwrap_or("minecraft"))),
            262 => QVariant::from(&QString::from(item.group.as_deref().unwrap_or(""))),
            263 => QVariant::from(&item.favorite),
            264 => QVariant::from(&(item.max_ram_mb.unwrap_or(4096) as i32)),
            265 => QVariant::from(&(item.play_time_minutes as i32)),
            _ => QVariant::default(),
        }
    }

    pub fn role_names(&self) -> QHash<QHashPair_i32_QByteArray> {
        let mut roles = QHash::<QHashPair_i32_QByteArray>::default();
        roles.insert(256, QByteArray::from("instanceId"));
        roles.insert(257, QByteArray::from("name"));
        roles.insert(258, QByteArray::from("mcVersion"));
        roles.insert(259, QByteArray::from("loader"));
        roles.insert(260, QByteArray::from("loaderVersion"));
        roles.insert(261, QByteArray::from("icon"));
        roles.insert(262, QByteArray::from("groupName"));
        roles.insert(263, QByteArray::from("favorite"));
        roles.insert(264, QByteArray::from("maxRamMb"));
        roles.insert(265, QByteArray::from("playtimeMinutes"));
        roles
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn sample_inst(id: &str, loader: &str, fav: bool, group: Option<&str>) -> Instance {
        serde_json::from_value(serde_json::json!({
            "id": id,
            "name": format!("Inst {id}"),
            "mc_version": "1.21.4",
            "loader": loader,
            "created_at": "2026-11-16T00:00:00Z",
            "play_time_minutes": 0,
            "favorite": fav,
            "group": group
        }))
        .unwrap()
    }

    #[test]
    fn filtered_move_preserves_non_matching_order() {
        let mut items = vec![
            sample_inst("a", "fabric", true, None),
            sample_inst("b", "vanilla", false, None),
            sample_inst("c", "fabric", true, None),
            sample_inst("d", "fabric", true, None),
        ];
        let vis = compute_filtered_indices(&items, "", "favorites");
        assert_eq!(vis, vec![0, 2, 3]);
        assert!(move_item_in_vec(&mut items, "a", "d"));
        let ids: Vec<&str> = items.iter().map(|i| i.id.as_str()).collect();
        assert_eq!(ids, vec!["b", "c", "d", "a"]);
        let vis_after = compute_filtered_indices(&items, "", "favorites");
        let vis_ids: Vec<&str> = vis_after
            .iter()
            .map(|&idx| items[idx].id.as_str())
            .collect();
        assert_eq!(vis_ids, vec!["c", "d", "a"]);
    }
}
