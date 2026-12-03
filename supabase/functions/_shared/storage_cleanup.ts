// The buckets the storage cleanup may remove files from. Anything else the
// database would list is ignored, so a mistake there cannot reach other
// buckets.
export const cleanupBuckets = ["contract-files", "travel-receipts"] as const;

export type StorageFile = { bucket_id: string; name: string };

/// The files per bucket, only for the cleanup's buckets and with names that
/// are plain object keys.
export const groupByBucket = (files: StorageFile[]): Map<string, string[]> => {
  const groups = new Map<string, string[]>();
  for (const file of files) {
    if (!(cleanupBuckets as readonly string[]).includes(file.bucket_id)) continue;
    if (typeof file.name !== "string" || file.name === "" || file.name.includes("..")) continue;
    const names = groups.get(file.bucket_id) ?? [];
    if (!names.includes(file.name)) names.push(file.name);
    groups.set(file.bucket_id, names);
  }
  return groups;
};
