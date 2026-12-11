# Model backups

Previous app models, kept outside `assets/` so they are not bundled in the APK.
To roll back, copy the four files from a folder here into `assets/model/`.

- `23class_128px_fullaug_beanmerge_v1_20261015/`: the model shipped before
  `23class_128px_fullaug_grouped_v1_20261211` (fp16, thresholds calibrated on
  the old val split). Its 95.3% test accuracy was measured on a split where
  about a third of val/test had copies in train, so it is not comparable with
  the grouped model's 94.5%.
