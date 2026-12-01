<script setup lang="ts">
import WustLabList from '~/components/content/WustLabList.vue'
import WustBlogList from '~/components/content/WustBlogList.vue'

defineProps<{ kind: 'labs' | 'blogs'; embedded?: boolean }>()
</script>

<template>
  <section :class="kind === 'labs' ? 'xupt-coder' : 'blog-components alumni-blogs'">
    <WustLabList v-if="kind === 'labs'" :embedded="embedded" />
    <WustBlogList v-else />
    <p v-if="kind === 'labs'" class="reference-note">武科大资料 · 用户提供 · 2026-09-22</p>
    <p v-else class="reference-note">武科大资料 · 用户提供，简介参考各博客公开介绍</p>
  </section>
</template>

<style scoped>
.alumni-blogs .reference-note { margin: 2rem 0; text-align: center; font-size: .8rem; color: var(--ui-text-muted); }
</style>
