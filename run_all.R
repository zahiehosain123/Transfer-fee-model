# Runs the whole analysis in order. From the repository root: Rscript run_all.R
for (f in sort(list.files("R", pattern = "^0[1-5].*\\.R$", full.names = TRUE))) {
  cat("\n==== ", f, " ====\n"); source(f, local = new.env())
}
