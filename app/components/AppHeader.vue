<script setup lang="ts">
import type { ContentNavigationItem } from '@nuxt/content'
const navigation = inject<Ref<ContentNavigationItem[]>>('navigation')
const wikiNavigation = computed(() => (navigation?.value || [])
  .filter(item => item.children?.length && item.path !== '/articles#about')
  .map(item => ({
    label: item.title,
    children: item.children?.map(page => ({
      label: page.title,
      to: page.path,
      exact: true,
      class: page.status === 'draft' ? 'wiki-header-draft' : undefined,
    })),
  })))
const { open: searchOpen } = useContentSearch()
</script>

<template>
  <UHeader :ui="{ container: 'max-w-[1440px]', left: 'gap-4', center: 'hidden', toggle: 'lg:flex xl:hidden', content: 'lg:block xl:hidden', overlay: 'lg:block xl:hidden' }">
    <template #left>
      <NuxtLink to="/" aria-label="WUST Wiki 首页"><AppHeaderLogo /></NuxtLink>
      <UContentSearchButton label="搜索" :collapsed="false" class="hidden md:flex">
        <template #trailing>
          <span class="search-keys" aria-label="Control K" @click.capture="searchOpen = true">
            <BlogKey code="Control" />
            <BlogKey code="k" text="K" ctrl />
          </span>
        </template>
      </UContentSearchButton>
    </template>
    <template #right>
      <UNavigationMenu :items="wikiNavigation" class="hidden xl:flex" :ui="{ link: 'text-sm px-2' }" />
      <UContentSearchButton class="md:hidden" />
      <UColorModeButton />
      <UButton
        icon="i-simple-icons-github"
        to="https://github.com/jiangescn/wust-wiki"
        target="_blank"
        rel="noopener noreferrer"
        color="neutral"
        variant="ghost"
        aria-label="WUST Wiki GitHub 仓库"
        title="GitHub 仓库"
      />
    </template>
    <template #body>
      <UNavigationMenu :items="wikiNavigation" orientation="vertical" />
    </template>
  </UHeader>
</template>
