@tool
extends EditorPlugin

## Godot n'exporte que la version importée d'un .scml (une scène), jamais le fichier source.
## Le jeu lit pourtant ce fichier source avec XMLParser pour les character maps (personnalisation) :
## ce greffon l'ajoute au pack exporté, au même chemin res://.

var _export := ExportScml.new()


func _enter_tree() -> void:
	add_export_plugin(_export)


func _exit_tree() -> void:
	remove_export_plugin(_export)


class ExportScml extends EditorExportPlugin:
	func _get_name() -> String:
		return "ExportScml"

	func _export_begin(_features: PackedStringArray, _is_debug: bool, _path: String, _flags: int) -> void:
		for chemin in _trouver_scml("res://"):
			add_file(chemin, FileAccess.get_file_as_bytes(chemin), false)

	func _trouver_scml(dossier: String) -> PackedStringArray:
		var resultat := PackedStringArray()
		for sous_dossier in DirAccess.get_directories_at(dossier):
			if sous_dossier.begins_with(".") or sous_dossier == "addons":
				continue
			resultat.append_array(_trouver_scml(dossier.path_join(sous_dossier)))
		for fichier in DirAccess.get_files_at(dossier):
			if fichier.get_extension() == "scml":
				resultat.append(dossier.path_join(fichier))
		return resultat
