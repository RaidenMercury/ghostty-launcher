#[cxx_qt::bridge]
pub mod qobject {
    unsafe extern "C++" {
        include!("cxx-qt-lib/qbytearray.h");
        type QByteArray = cxx_qt_lib::QByteArray;
        include!("cxx-qt-lib/qhash_i32_QByteArray.h");
        type QHash_i32_QByteArray = cxx_qt_lib::QHash<cxx_qt_lib::QHashPair_i32_QByteArray>;
        include!("cxx-qt-lib/qmodelindex.h");
        type QModelIndex = cxx_qt_lib::QModelIndex;
        include!("cxx-qt-lib/qstring.h");
        type QString = cxx_qt_lib::QString;
        include!("cxx-qt-lib/qvariant.h");
        type QVariant = cxx_qt_lib::QVariant;
    }

    unsafe extern "C++Qt" {
        include!(<QtCore/QAbstractListModel>);
        #[qobject]
        type QAbstractListModel;
    }

    extern "RustQt" {
        #[qobject]
        #[qml_element]
        #[base = QAbstractListModel]
        #[qproperty(i32, count)]
        #[qproperty(QString, selected_id)]
        #[qproperty(QString, selected_name)]
        #[qproperty(QString, selected_loader)]
        #[qproperty(QString, selected_mc_version)]
        #[qproperty(i64, selected_memory_max_mb)]
        #[qproperty(i64, selected_play_time_minutes)]
        type InstanceListModel = super::InstanceListModelRust;

        #[qinvokable]
        fn reload(self: Pin<&mut InstanceListModel>);

        #[qinvokable]
        fn select_index(self: Pin<&mut InstanceListModel>, index: i32);

        #[qinvokable]
        fn toggle_favorite(self: Pin<&mut InstanceListModel>, id: &QString);
    }

    unsafe extern "RustQt" {
        #[inherit]
        #[cxx_name = "beginResetModel"]
        unsafe fn begin_reset_model(self: Pin<&mut InstanceListModel>);

        #[inherit]
        #[cxx_name = "endResetModel"]
        unsafe fn end_reset_model(self: Pin<&mut InstanceListModel>);

        #[qinvokable]
        #[cxx_name = "rowCount"]
        #[cxx_override]
        fn row_count(self: &InstanceListModel, parent: &QModelIndex) -> i32;

        #[qinvokable]
        #[cxx_override]
        fn data(self: &InstanceListModel, index: &QModelIndex, role: i32) -> QVariant;

        #[qinvokable]
        #[cxx_name = "roleNames"]
        #[cxx_override]
        fn role_names(self: &InstanceListModel) -> QHash_i32_QByteArray;
    }

    impl cxx_qt::Initialize for InstanceListModel {}
}

use core::pin::Pin;
use cxx_qt::CxxQtType;
use cxx_qt_lib::{QByteArray, QHash, QHashPair_i32_QByteArray, QModelIndex, QString, QVariant};
use ghostty_core::instances::InstanceManager;
use ghostty_core::launcher::LauncherManager;
use ghostty_core::models::Instance;

const ROLE_ID: i32 = 0x0100 + 1;
const ROLE_NAME: i32 = 0x0100 + 2;
const ROLE_MC_VERSION: i32 = 0x0100 + 3;
const ROLE_LOADER: i32 = 0x0100 + 4;
const ROLE_FAVORITE: i32 = 0x0100 + 5;
const ROLE_PLAY_TIME: i32 = 0x0100 + 6;
const ROLE_MEMORY_MAX: i32 = 0x0100 + 7;

#[derive(Default)]
pub struct InstanceListModelRust {
    items: Vec<Instance>,
    count: i32,
    selected_id: QString,
    selected_name: QString,
    selected_loader: QString,
    selected_mc_version: QString,
    selected_memory_max_mb: i64,
    selected_play_time_minutes: i64,
}

impl cxx_qt::Initialize for qobject::InstanceListModel {
    fn initialize(self: Pin<&mut Self>) {
        self.reload();
    }
}

fn build_role_names() -> QHash<QHashPair_i32_QByteArray> {
    let mut roles = QHash::<QHashPair_i32_QByteArray>::default();
    roles.insert(ROLE_ID, QByteArray::from("instanceId"));
    roles.insert(ROLE_NAME, QByteArray::from("name"));
    roles.insert(ROLE_MC_VERSION, QByteArray::from("mcVersion"));
    roles.insert(ROLE_LOADER, QByteArray::from("loader"));
    roles.insert(ROLE_FAVORITE, QByteArray::from("favorite"));
    roles.insert(ROLE_PLAY_TIME, QByteArray::from("playTimeMinutes"));
    roles.insert(ROLE_MEMORY_MAX, QByteArray::from("memoryMaxMb"));
    roles
}

impl qobject::InstanceListModel {
    pub fn reload(mut self: Pin<&mut Self>) {
        let loaded = LauncherManager::load_instances().unwrap_or_default();
        let prev_selected = self.selected_id().to_string();

        unsafe {
            self.as_mut().begin_reset_model();
        }
        self.as_mut().rust_mut().items = loaded;
        unsafe {
            self.as_mut().end_reset_model();
        }

        let len = self.rust().items.len() as i32;
        self.as_mut().set_count(len);

        let next_idx = self
            .rust()
            .items
            .iter()
            .position(|inst| inst.id == prev_selected)
            .unwrap_or(0);
        if len > 0 {
            self.as_mut().select_index(next_idx as i32);
        } else {
            self.as_mut().clear_selection();
        }
    }

    fn clear_selection(mut self: Pin<&mut Self>) {
        self.as_mut().set_selected_id(QString::default());
        self.as_mut().set_selected_name(QString::default());
        self.as_mut().set_selected_loader(QString::default());
        self.as_mut().set_selected_mc_version(QString::default());
        self.as_mut().set_selected_memory_max_mb(4096);
        self.as_mut().set_selected_play_time_minutes(0);
    }

    pub fn select_index(mut self: Pin<&mut Self>, index: i32) {
        let maybe_inst = usize::try_from(index)
            .ok()
            .and_then(|idx| self.rust().items.get(idx))
            .cloned();

        if let Some(inst) = maybe_inst {
            self.as_mut().set_selected_id(QString::from(&inst.id));
            self.as_mut().set_selected_name(QString::from(&inst.name));
            self.as_mut().set_selected_loader(QString::from(&inst.loader));
            self.as_mut()
                .set_selected_mc_version(QString::from(&inst.mc_version));
            self.as_mut()
                .set_selected_memory_max_mb(inst.max_ram_mb.unwrap_or(4096) as i64);
            self.as_mut()
                .set_selected_play_time_minutes(inst.play_time_minutes as i64);
        }
    }

    pub fn toggle_favorite(mut self: Pin<&mut Self>, id: &QString) {
        let id_str = id.to_string();
        if let Some(mut inst) = self.rust().items.iter().find(|i| i.id == id_str).cloned() {
            inst.favorite = !inst.favorite;
            if InstanceManager::update_instance(inst).is_ok() {
                self.as_mut().reload();
            }
        }
    }

    pub fn row_count(&self, parent: &QModelIndex) -> i32 {
        if parent.is_valid() {
            return 0;
        }
        self.rust().items.len() as i32
    }

    pub fn data(&self, index: &QModelIndex, role: i32) -> QVariant {
        if !index.is_valid() {
            return QVariant::default();
        }
        let Ok(row) = usize::try_from(index.row()) else {
            return QVariant::default();
        };
        let Some(inst) = self.rust().items.get(row) else {
            return QVariant::default();
        };

        match role {
            ROLE_ID => QVariant::from(&QString::from(&inst.id)),
            ROLE_NAME => QVariant::from(&QString::from(&inst.name)),
            ROLE_MC_VERSION => QVariant::from(&QString::from(&inst.mc_version)),
            ROLE_LOADER => QVariant::from(&QString::from(&inst.loader)),
            ROLE_FAVORITE => QVariant::from(&inst.favorite),
            ROLE_PLAY_TIME => QVariant::from(&(inst.play_time_minutes as i64)),
            ROLE_MEMORY_MAX => QVariant::from(&(inst.max_ram_mb.unwrap_or(4096) as i64)),
            _ => QVariant::default(),
        }
    }

    pub fn role_names(&self) -> QHash<QHashPair_i32_QByteArray> {
        build_role_names()
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn role_names_contain_expected_qml_keys() {
        let roles = build_role_names();
        assert!(roles.contains(&ROLE_ID));
        assert!(roles.contains(&ROLE_NAME));
        assert!(roles.contains(&ROLE_MC_VERSION));
        assert!(roles.contains(&ROLE_LOADER));
        assert!(roles.contains(&ROLE_FAVORITE));
    }
}
