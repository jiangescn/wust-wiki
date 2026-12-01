<script setup lang="ts">
import { Icon } from '@iconify/vue'
import blogList from '~/data/coder/blog.json'
import FeedCard from '~/clarity/components/FeedCard.vue'
import type { FeedEntry } from '~/clarity/types/feed'
import type { Arch } from '~/utils/icon'

// Preserve optional FeedCard metadata; omit empty error and feed values.
const entries: (Omit<FeedEntry, 'icon' | 'archs'> & { icon?: string; archs?: string[] })[] = blogList
const blogs = ref<FeedEntry[]>(entries.map(blog => ({
  author: blog.author,
  title: blog.title,
  desc: blog.desc,
  comment: blog.comment,
  archs: blog.archs?.map(arch => arch as Arch),
  link: blog.link,
  avatar: blog.avatar,
  icon: blog.avatar,
  feed: blog.feed || undefined,
})))
const shuffleBlogs = () => blogs.value.sort(() => Math.random() - 0.5)

onNuxtReady(() => {
  if (!location.search.includes('shuffle=false'))
    shuffleBlogs()
})
</script>

<template>
  <h1 class="center-line">
    武科大校友博客索引
    <button type="button" class="shuffle-btn" aria-label="随机排序" title="随机排序" @click="shuffleBlogs">
      <Icon icon="ri:shuffle-fill" aria-hidden="true" />
    </button>
  </h1>

  <div class="center-line vp-doc">
    原来你也写博客
  </div>

  <TransitionGroup tag="section" class="blogs" name="float-in">
    <div v-for="blog in blogs" :key="blog.link">
      <FeedCard v-bind="blog" />
    </div>
  </TransitionGroup>
</template>

<style scoped>
.blogs {
  display: grid;
  grid-template-columns: repeat(auto-fill, minmax(12em, 1fr));
  gap: 0.5em;
  margin: 2em auto;
}

:deep(.feed-card.feed-card) { width: auto; margin: 0; }

@media (max-width: 600px) {
  .blogs { grid-template-columns: repeat(auto-fill, minmax(5em, 1fr)); font-size: .9em; }
  :deep(.feed-card) { flex-direction: column; text-align: center; }
  :deep(.feed-card .avatar.avatar) { margin: 0 0 .2em; }
}

.center-line {
  margin: 2em 0 2rem;
  font: revert;
  text-align: center;
}

.shuffle-btn {
  display: inline-flex;
  align-items: center;
  justify-content: center;
  min-width: 2rem;
  min-height: 2rem;
  margin-left: .25rem;
  border-radius: .375rem;
  color: var(--ui-text-muted);
  vertical-align: middle;
  cursor: pointer;
}
.shuffle-btn:hover { background: var(--ui-bg-muted); color: var(--ui-primary); }
.shuffle-btn:focus-visible { outline: 2px solid var(--ui-primary); outline-offset: 3px; }

.float-in-move {
  contain: paint;
  pointer-events: none;
  transition: transform 0.3s;
}
</style>
