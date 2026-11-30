<script setup lang="ts">
import CoderDirectory from '~/components/content/CoderDirectory.vue'
definePageMeta({ layout: false })
useCanonicalPage()
useSeoMeta({ title: '武科大校友博客', description: '浏览武汉科技大学学生和校友维护的个人博客。' })
</script>

<template>
  <main class="xupt-coder-page">
    <CoderDirectory kind="blogs" />
    <p class="coder-contribute">
      想推荐更多武科大校友博客？
      <a href="https://github.com/jiangescn/wust-wiki/issues">
        前往 GitHub Issues 补充博客信息
      </a>
    </p>
  </main>
</template>
