import Lake
open Lake DSL

package guidelineCompiler where
  version := v!"0.1.0"
  description := "Guideline Compiler — deterministic quality verification for LLM-generated guideline drafts (Quest 005, GeistRank)"

@[default_target]
lean_lib GuidelineCompiler where
  roots := #[`GuidelineCompiler]
