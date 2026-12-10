package com.totv.plus

import androidx.core.content.FileProvider

/** مزوّد ملفات خاص بتثبيت التحديث (اسم مستقل كي لا يتعارض مع مزوّدات المكتبات الأخرى) */
class ApkFileProvider : FileProvider()
