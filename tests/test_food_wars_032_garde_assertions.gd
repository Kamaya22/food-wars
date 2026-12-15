extends GutTest

# Régression du ticket food-wars-032 — « assert_string_contains : des appels passent
# leur message explicatif dans le paramètre match_case ».
#
# Sous GUT 9.5.0, les trois assertions de chaînes ont pour signature
# (text, search, match_case=true) : AUCUNE ne prend de message. Une phrase placée
# en troisième position disparaît du rapport d'échec (on y lit « match_case=<la
# phrase> ») et impose à match_case une valeur fortuite — vraie si la phrase est
# non vide, FAUSSE si elle est vide, ce qui rendrait l'assertion insensible à la
# casse sans que rien ne le signale.
#
# Ce garde relit statiquement tous les fichiers res://tests/*.gd et échoue dès
# qu'un de ces appels reçoit un littéral de chaîne en troisième argument. Le
# lecteur ignore commentaires et chaînes, et suit les appels étalés sur plusieurs
# lignes. La forme attendue pour un contrôle de sous-chaîne avec message est
# assert_true(<texte>.contains(<recherche>), <message>).
#
# Les échantillons de la contre-épreuve sont assemblés par concaténation, pour que
# ce fichier ne contienne lui-même aucun appel fautif lisible par le garde.

const TESTS_DIR := "res://tests"
const GUARDED := ["contains", "starts_with", "ends_with"]
const PREFIX := "assert_string_"

# --- lecteur ---

# Renvoie une entrée « ligne: appel » par appel fautif trouvé dans `src`.
static func find_offenders(src: String) -> PackedStringArray:
    var out := PackedStringArray()
    var i := 0
    var line := 1
    var n := src.length()
    while i < n:
        var c := src[i]
        if c == "\n":
            line += 1
            i += 1
        elif c == "#":
            while i < n and src[i] != "\n":
                i += 1
        elif c == "\"" or c == "'":
            var end := _skip_string(src, i)
            line += src.substr(i, end - i).count("\n")
            i = end
        elif src.substr(i, PREFIX.length()) == PREFIX and (i == 0 or not _is_ident(src[i - 1])):
            var name_end := i + PREFIX.length()
            while name_end < n and _is_ident(src[name_end]):
                name_end += 1
            var suffix := src.substr(i + PREFIX.length(), name_end - i - PREFIX.length())
            var open := name_end
            while open < n and (src[open] == " " or src[open] == "\t"):
                open += 1
            if GUARDED.has(suffix) and open < n and src[open] == "(":
                var args := _split_args(src, open)
                if args.size() >= 3 and _is_string_literal(String(args[2]).strip_edges()):
                    out.append("%d: %s%s(…, %s)" % [line, PREFIX, suffix, String(args[2]).strip_edges()])
            line += src.substr(i, name_end - i).count("\n")
            i = name_end
        else:
            i += 1
    return out

static func _is_ident(c: String) -> bool:
    return c == "_" or (c >= "a" and c <= "z") or (c >= "A" and c <= "Z") or (c >= "0" and c <= "9")

static func _is_string_literal(arg: String) -> bool:
    for p in ["\"", "'", "&\"", "&'", "^\"", "^'"]:
        if arg.begins_with(p):
            return true
    return false

# Index juste après la chaîne qui commence en `start` (simple, double ou triple).
static func _skip_string(src: String, start: int) -> int:
    var q := src[start]
    var n := src.length()
    if src.substr(start, 3) == q + q + q:
        var close := src.find(q + q + q, start + 3)
        return n if close == -1 else close + 3
    var i := start + 1
    while i < n:
        if src[i] == "\\":
            i += 2
        elif src[i] == q or src[i] == "\n":
            return i + 1
        else:
            i += 1
    return n

# Arguments de premier niveau de l'appel dont la parenthèse ouvrante est en `open`.
static func _split_args(src: String, open: int) -> PackedStringArray:
    var args := PackedStringArray()
    var depth := 0
    var i := open
    var arg_start := open + 1
    var n := src.length()
    while i < n:
        var c := src[i]
        if c == "\"" or c == "'":
            i = _skip_string(src, i)
            continue
        if c == "#":
            while i < n and src[i] != "\n":
                i += 1
            continue
        if c == "(" or c == "[" or c == "{":
            depth += 1
        elif c == ")" or c == "]" or c == "}":
            depth -= 1
            if depth == 0:
                args.append(src.substr(arg_start, i - arg_start))
                return args
        elif c == "," and depth == 1:
            args.append(src.substr(arg_start, i - arg_start))
            arg_start = i + 1
        i += 1
    return args

# --- garde ---

func test_aucune_assertion_de_chaine_ne_recoit_un_message_en_match_case():
    var dir := DirAccess.open(TESTS_DIR)
    assert_not_null(dir, "le dossier des tests doit être lisible")
    if dir == null:
        return
    var scanned := 0
    var offenders := PackedStringArray()
    for f in dir.get_files():
        if not (f.begins_with("test_") and f.ends_with(".gd")):
            continue
        scanned += 1
        var path := TESTS_DIR + "/" + f
        for o in find_offenders(FileAccess.get_file_as_string(path)):
            offenders.append("%s:%s" % [path, o])
    assert_gt(scanned, 1, "le garde doit avoir relu des fichiers de test")
    assert_true(offenders.is_empty(),
        "assert_string_contains/starts_with/ends_with n'ont pas de paramètre de message : "
        + "le 3e argument est match_case. Utiliser assert_true(<texte>.contains(<recherche>), <message>). "
        + "Fautifs :\n" + "\n".join(offenders))

# --- contre-épreuve : le lecteur sait désigner un fautif ---

func _call(suffix: String, args: String) -> String:
    return PREFIX + suffix + "(" + args + ")"

func test_le_lecteur_designe_un_message_place_en_match_case():
    for suffix in GUARDED:
        var bad := "func test_x():\n    " + _call(suffix, "t, \"x\", \"un message\"") + "\n"
        var found := find_offenders(bad)
        assert_eq(found.size(), 1, "%s fautif doit être désigné, vu : %s" % [suffix, str(found)])
        if found.size() == 1:
            assert_true(found[0].begins_with("2: "), "la ligne du fautif est juste, vu : %s" % found[0])

func test_le_lecteur_suit_un_appel_sur_plusieurs_lignes_et_les_guillemets_simples():
    var bad := "\n\n" + _call("contains", "f(a, b),\n        \"x, y\",\n        'message (avec parenthèse'")
    var found := find_offenders(bad)
    assert_eq(found.size(), 1, "appel étalé désigné, vu : %s" % str(found))
    if found.size() == 1:
        assert_true(found[0].begins_with("3: "), "la ligne de l'appel est citée, vu : %s" % found[0])
    assert_eq(find_offenders(_call("ends_with", "t, \"x\", \"\"")).size(), 1,
        "un message vide est fautif aussi : il rendrait l'assertion insensible à la casse")

func test_le_lecteur_laisse_passer_les_formes_correctes():
    var good := "\n".join(PackedStringArray([
        _call("contains", "t, \"x\""),
        _call("contains", "t, \"a, b\", false"),
        _call("starts_with", "t, \"x\", true"),
        _call("ends_with", "t, g(\"a\", \"b\")"),
        "# " + _call("contains", "t, \"x\", \"dans un commentaire\""),
        "var s := '" + _call("contains", "t, \"x\", \"dans une chaîne\"") + "'",
        "my_" + _call("contains", "t, \"x\", \"autre fonction\""),
        "assert_true(t.contains(\"x\"), \"le bon remplaçant\")",
    ]))
    assert_eq(find_offenders(good), PackedStringArray(), "aucune forme correcte n'est désignée")
