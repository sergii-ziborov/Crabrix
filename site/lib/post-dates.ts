type DatedPost = { date: string; modifiedDate?: string };

export const postModificationDate = (post: DatedPost) => post.modifiedDate ?? post.date;
