import i18n from '@/lang';

export function getLanguage() {
    const stored = localStorage.getItem('lang');
    return stored === 'zh' || stored === 'en' ? stored : 'en';
}

export function getLabel(row: any) {
    const lang = getLanguage();
    if (row.label && typeof row.label[lang] === 'string' && row.label[lang] !== '') {
        return row.label[lang];
    }
    if (lang === 'zh') {
        return row.labelZh;
    }
    return row.labelEn;
}

export function getDescription(row: any) {
    const lang = getLanguage();
    if (row.description && typeof row.description[lang] === 'string' && row.description[lang] !== '') {
        return row.description[lang];
    }
    return '';
}

export function getDBName(length: number): string {
    const chars = 'abcdefhijkmnprstwxyz2345678';
    let result = '';
    for (let i = 0; i < length; i++) {
        result += chars.charAt(Math.floor(Math.random() * chars.length));
    }
    return result;
}

export function getRuntimeLabel(type: string) {
    if (type == 'appstore') {
        return i18n.global.t('menu.apps');
    }
    if (type == 'local') {
        return i18n.global.t('commons.table.local');
    }
    return '';
}
