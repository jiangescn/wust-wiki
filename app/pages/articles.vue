<script setup lang="ts">
import { directoryShortcuts, getArticleDirectory } from '~/data/article-categories'
definePageMeta({ layout: false })
useCanonicalPage()
useSeoMeta({ title: '全部文章', description: '查阅 WUST Wiki 的校园、学习与生活文章。' })
const { data: pages } = await useAsyncData('all-articles', () => queryCollection('docs')
  .where('path', 'NOT LIKE', '%/.navigation%').select('path', 'title', 'status', 'updated').all())
const directory = computed(() => getArticleDirectory(pages.value || []))
</script>
<template>
  <main class="wiki-articles">
    <h1>全部文章</h1>
    <nav class="wiki-directory-shortcuts" aria-label="常用入口">
      <NuxtLink v-for="item in directoryShortcuts" :key="item.path" :to="item.path">{{ item.title }}</NuxtLink>
    </nav>
    <section v-for="group in directory.groups" :id="group.id" :key="group.id" class="wiki-article-group" :aria-labelledby="`${group.id}-title`">
      <h2 :id="`${group.id}-title`">{{ group.title }}</h2>
      <ul class="wiki-article-list">
        <li v-for="page in group.pages" :key="page.path">
          <NuxtLink :to="page.path" :class="{ 'wiki-directory-draft': page.status === 'draft' }">{{ page.title }}</NuxtLink>
          <span v-if="page.status === 'draft'" class="wiki-draft-label">待补充</span>
          <time v-else-if="page.updated" :datetime="page.updated">{{ page.updated }}</time>
        </li>
      </ul>
    </section>
    <ul v-if="directory.changelog" class="wiki-article-list wiki-article-group">
      <li>
        <NuxtLink :to="directory.changelog.path">{{ directory.changelog.title }}</NuxtLink>
        <time v-if="directory.changelog.updated" :datetime="directory.changelog.updated">{{ directory.changelog.updated }}</time>
      </li>
    </ul>
  </main>
</template>
