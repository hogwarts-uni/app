class ApiException implements Exception {
  const ApiException({
    required this.statusCode,
    required this.message,
    this.code,
  });

  final int statusCode;
  final String message;
  final String? code;

  String get displayMessage {
    switch (code) {
      case 'invalid-email':
        return '请输入有效邮箱';
      case 'weak-password':
        return '密码至少 8 位';
      case 'email-taken':
        return '该邮箱已注册';
      case 'invalid-credentials':
        return '邮箱或密码错误';
      case 'invalid-session':
        return '登录已失效，请重新登录';
      case 'invalid-request':
        return '请求参数不完整';
      case 'invalid-image':
        return '仅支持 JPEG / PNG / WebP 图片';
      case 'payload-too-large':
        return '单张照片不能超过 10 MB';
      case 'invalid-photo-key':
        return '照片信息异常，请重新拍摄';
      case 'photo-not-found':
        return '照片上传失败，请重试';
      case 'photo-already-used':
        return '照片已被使用，请重新拍摄';
      case 'post-not-found':
        return '帖子不存在';
      case 'team-name-taken':
        return '团队名称已存在';
      case 'team-not-found':
        return '团队不存在';
      case 'invalid-invite-code':
        return '邀请码无效';
      case 'not-team-founder':
        return '只有团队创始人可以重新生成邀请码';
      case 'invalid-response':
        return '服务器返回了无法解析的响应';
      case 'internal-error':
        return '服务器错误，请稍后重试';
      default:
        return message;
    }
  }

  @override
  String toString() => 'ApiException($statusCode, $code: $message)';
}
