import QICNLean
import Lean.Elab.Command

open Lean Elab Command

-- Enumerate by declaring module, including public definitions and instances.
run_cmd do
  let env ← getEnv
  let modules := env.allImportedModuleNames
  let names := env.constants.fold (init := #[]) fun names name _ =>
    match env.getModuleIdxFor? name with
    | some idx =>
      if (`QICNLean).isPrefixOf modules[idx.toNat]! &&
          !isPrivateName name && !name.isInternal then names.push name else names
    | none => names
  if names.isEmpty then
    throwError "No public QICNLean declarations found"
  IO.println s!"QICN_PUBLIC_DECLARATIONS={names.size}"
  for name in names.qsort Name.quickLt do
    elabCommand (← `(#print axioms $(mkIdent name)))
