# IAM permissions for the AWS Load Balancer Controller (it creates ALBs from Ingress objects)
resource "aws_iam_policy" "lbc" {
  name   = "proj2-aws-load-balancer-controller"
  policy = file("${path.module}/lbc_iam_policy.json")
}

resource "aws_iam_role" "lbc" {
  name               = "proj2-aws-load-balancer-controller"
  assume_role_policy = data.aws_iam_policy_document.pod_trust.json
}

resource "aws_iam_role_policy_attachment" "lbc" {
  role       = aws_iam_role.lbc.name
  policy_arn = aws_iam_policy.lbc.arn
}

# Link the controller's ServiceAccount to the role (Pod Identity)
resource "aws_eks_pod_identity_association" "lbc" {
  cluster_name    = module.eks.cluster_name
  namespace       = "kube-system"
  service_account = "aws-load-balancer-controller"
  role_arn        = aws_iam_role.lbc.arn
}
