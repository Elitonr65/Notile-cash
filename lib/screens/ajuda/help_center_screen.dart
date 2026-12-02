import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';

class _HelpArticle {
  final String section;
  final String question;
  final String answer;
  final List<String> keywords;

  const _HelpArticle({
    required this.section,
    required this.question,
    required this.answer,
    this.keywords = const [],
  });

  bool matches(String query) {
    if (query.isEmpty) return true;

    final content = [
      section,
      question,
      answer,
      ...keywords,
    ].join(' ').toLowerCase();

    return content.contains(query);
  }
}

class HelpCenterScreen extends StatefulWidget {
  const HelpCenterScreen({super.key});

  @override
  State<HelpCenterScreen> createState() => _HelpCenterScreenState();
}

class _HelpCenterScreenState extends State<HelpCenterScreen> {
  final TextEditingController _searchController = TextEditingController();

  String _query = '';

  static const List<_HelpArticle> _articles = [
    // --------------------------------------------------------
    // PRIMEIROS PASSOS
    // --------------------------------------------------------
    _HelpArticle(
      section: 'Primeiros passos',
      question: 'Como funciona o NOTILE CASH?',
      answer:
          'O NOTILE CASH permite registrar pedidos, ganhos, '
          'recompensas e saques. Os registros alimentam o '
          'resumo financeiro, os relatórios e os comparativos. '
          'Os dados ficam armazenados localmente no aparelho.',
      keywords: ['começar', 'início', 'aplicativo', 'funcionamento'],
    ),

    _HelpArticle(
      section: 'Primeiros passos',
      question: 'Como funciona o fluxo PENDENTE, CONFERIDO e LANÇADO?',
      answer:
          'PENDENTE: pedido registrado e aguardando conferência. '
          'CONFERIDO: pedido verificado e aguardando lançamento. '
          'LANÇADO: etapa final; somente nesse estado o valor do '
          'pedido entra nas receitas realizadas, relatórios e saldo. '
          'As transições ficam registradas no histórico do pedido.',
      keywords: [
        'pedido',
        'status',
        'pendente',
        'conferido',
        'lançado',
        'receita',
      ],
    ),

    // --------------------------------------------------------
    // PEDIDOS
    // --------------------------------------------------------
    _HelpArticle(
      section: 'Pedidos',
      question:
          'Por que pedidos pendentes ou conferidos não aparecem como ganho?',
      answer:
          'PENDENTE e CONFERIDO ainda não são receita realizada. '
          'O sistema só contabiliza o valor do pedido quando ele '
          'passa para LANÇADO. Assim, o mesmo pedido não é somado '
          'mais de uma vez no saldo ou nos relatórios financeiros.',
      keywords: [
        'pendente',
        'conferido',
        'lançado',
        'saldo',
        'ganhos',
        'receita',
      ],
    ),

    _HelpArticle(
      section: 'Pedidos',
      question: 'Quando o pedido entra no resumo financeiro?',
      answer:
          'Quando seu status passa para LANCADO. A data '
          'considerada para o movimento financeiro é a data '
          'do lançamento, quando disponível.',
      keywords: ['lançar', 'resumo', 'dashboard', 'data'],
    ),

    // --------------------------------------------------------
    // GANHOS E SAQUES
    // --------------------------------------------------------
    _HelpArticle(
      section: 'Ganhos e saques',
      question: 'Bônus e recompensas entram no saldo?',
      answer:
          'Sim. Os bônus e as recompensas são considerados '
          'entradas financeiras. Eles aparecem nos resumos '
          'e nos relatórios conforme a data de registro.',
      keywords: ['bônus', 'bonus', 'recompensas', 'entrada'],
    ),

    _HelpArticle(
      section: 'Ganhos e saques',
      question: 'Como os saques afetam o saldo líquido?',
      answer:
          'Os saques são registrados como saídas financeiras '
          'e reduzem o saldo líquido do período. O cálculo '
          'considera as entradas realizadas menos os saques.',
      keywords: ['saque', 'retirada', 'saídas', 'saldo'],
    ),

    _HelpArticle(
      section: 'Ganhos e saques',
      question: 'O que compõe o saldo líquido?',
      answer:
          'O saldo líquido é calculado pela soma dos pedidos '
          'LANÇADOS, bônus e recompensas, descontando os '
          'saques registrados no período. Pedidos PENDENTES e '
          'CONFERIDOS são apresentados separadamente e não entram '
          'na receita realizada.',
      keywords: ['cálculo', 'total', 'saldo', 'financeiro'],
    ),

    // --------------------------------------------------------
    // METAS E NOTIFICACOES
    // --------------------------------------------------------
    _HelpArticle(
      section: 'Metas e notificações',
      question: 'Como funcionam as metas financeiras?',
      answer:
          'É possível configurar metas diárias, semanais e '
          'mensais. O acompanhamento utiliza os valores '
          'financeiros registrados no aplicativo.',
      keywords: ['meta', 'objetivo', 'diária', 'semanal', 'mensal'],
    ),

    _HelpArticle(
      section: 'Metas e notificações',
      question: 'Como ativar os alertas de metas?',
      answer:
          'Acesse Metas financeiras pelo menu lateral e '
          'ative a opção de notificações. O Android pode '
          'solicitar autorização para exibir notificações. '
          'Confira também as permissões do NOTILE CASH nas '
          'configurações do aparelho.',
      keywords: ['alerta', 'notificação', 'permissão', 'android'],
    ),

    // --------------------------------------------------------
    // RELATORIOS E EXPORTACOES
    // --------------------------------------------------------
    _HelpArticle(
      section: 'Relatórios e exportações',
      question: 'Como consultar um período financeiro?',
      answer:
          'Acesse Relatórios e selecione o período desejado. '
          'Os registros são organizados por data e tipo de '
          'movimentação, permitindo acompanhar pedidos, '
          'bônus, recompensas e saques.',
      keywords: ['relatório', 'período', 'consulta', 'data'],
    ),

    _HelpArticle(
      section: 'Relatórios e exportações',
      question: 'Como exportar os dados financeiros?',
      answer:
          'Na área de relatórios, utilize as opções de '
          'exportação disponíveis para gerar arquivos CSV '
          'ou Excel. Depois de gerar o arquivo, escolha a '
          'opção de compartilhamento ou salvamento oferecida '
          'pelo aparelho.',
      keywords: ['exportar', 'csv', 'excel', 'planilha', 'arquivo'],
    ),

    _HelpArticle(
      section: 'Relatórios e exportações',
      question: 'A exportação substitui o backup?',
      answer:
          'Não. Os arquivos CSV e Excel servem para consulta '
          'e análise dos registros. Para proteger ou recuperar '
          'os dados do aplicativo, utilize a função de backup '
          'e restauração.',
      keywords: ['backup', 'restaurar', 'planilha', 'segurança'],
    ),

    // --------------------------------------------------------
    // FERRAMENTAS FINANCEIRAS
    // --------------------------------------------------------
    _HelpArticle(
      section: 'Ferramentas financeiras',
      question: 'Para que serve o calendário financeiro?',
      answer:
          'O calendário organiza as movimentações por dia e '
          'mês. Ele diferencia pedidos PENDENTES, CONFERIDOS e '
          'LANÇADOS, além de entradas e saques nas respectivas datas.',
      keywords: ['calendário', 'dia', 'mês', 'movimentação'],
    ),

    _HelpArticle(
      section: 'Ferramentas financeiras',
      question: 'Como funcionam os comparativos de desempenho?',
      answer:
          'Os comparativos mostram o desempenho do mês '
          'selecionado em relação ao período equivalente '
          'do mês anterior. São exibidos indicadores de '
          'entradas, saídas, saldo líquido, pedidos lançados, '
          'ticket médio e contagens e valores PENDENTES e CONFERIDOS.',
      keywords: ['comparativo', 'desempenho', 'gráfico', 'evolução'],
    ),

    _HelpArticle(
      section: 'Ferramentas financeiras',
      question: 'Para que serve a calculadora financeira?',
      answer:
          'A calculadora auxilia nas estimativas de valor '
          'médio e quantidade de pedidos por dia. Utilize '
          'os resultados como referência para seu planejamento.',
      keywords: ['calculadora', 'média', 'pedidos por dia'],
    ),

    // --------------------------------------------------------
    // BACKUP E SEGURANCA
    // --------------------------------------------------------
    _HelpArticle(
      section: 'Backup e segurança',
      question: 'Como proteger meus dados?',
      answer:
          'Crie backups regularmente e mantenha os arquivos '
          'em um local seguro. O backup protegido deve ser '
          'tratado como informação privada: não compartilhe '
          'o arquivo com pessoas não autorizadas.',
      keywords: ['backup', 'proteção', 'segurança', 'arquivo'],
    ),

    _HelpArticle(
      section: 'Backup e segurança',
      question: 'O que devo fazer antes de restaurar um backup?',
      answer:
          'Antes da restauração, crie um backup atualizado '
          'dos dados atuais. A restauração recupera os dados '
          'contidos no arquivo selecionado e pode substituir '
          'o estado financeiro atual do aplicativo. Confira '
          'o arquivo escolhido antes de confirmar.',
      keywords: ['restauração', 'restaurar', 'recuperar', 'substituir'],
    ),

    _HelpArticle(
      section: 'Backup e segurança',
      question: 'Meus dados ficam na internet?',
      answer:
          'O NOTILE CASH utiliza armazenamento local no '
          'aparelho. Não considere os dados sincronizados '
          'automaticamente com outro dispositivo ou serviço '
          'na nuvem. Para transferir ou recuperar registros, '
          'utilize os recursos de backup disponíveis.',
      keywords: ['offline', 'internet', 'nuvem', 'local', 'sincronização'],
    ),

    _HelpArticle(
      section: 'Backup e segurança',
      question: 'O que acontece se eu trocar de aparelho?',
      answer:
          'Antes de trocar de aparelho, gere um backup e '
          'guarde o arquivo em um local seguro. No novo '
          'dispositivo, utilize a função de restauração '
          'para recuperar os dados, conforme as opções '
          'disponíveis no aplicativo.',
      keywords: ['trocar', 'celular', 'aparelho', 'transferir'],
    ),
  ];

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<_HelpArticle> get _filteredArticles {
    final query = _query.trim().toLowerCase();

    return _articles.where((article) => article.matches(query)).toList();
  }

  Widget _buildSearchField() {
    return TextField(
      controller: _searchController,
      onChanged: (value) {
        setState(() {
          _query = value;
        });
      },
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: 'Pesquisar uma dúvida...',
        prefixIcon: const Icon(Icons.search_rounded),
        suffixIcon: _query.isEmpty
            ? null
            : IconButton(
                tooltip: 'Limpar pesquisa',
                icon: const Icon(Icons.close_rounded),
                onPressed: () {
                  _searchController.clear();
                  setState(() {
                    _query = '';
                  });
                },
              ),
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 15,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.all(19),
      decoration: BoxDecoration(
        color: AppColors.primary,
        borderRadius: BorderRadius.circular(17),
      ),
      child: const Row(
        children: [
          Icon(Icons.support_agent_rounded, color: Colors.white, size: 38),
          SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Como podemos ajudar?',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                SizedBox(height: 5),
                Text(
                  'Consulte orientações sobre os recursos '
                  'do NOTILE CASH.',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 11,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSection(String section, List<_HelpArticle> articles) {
    return Card(
      color: Colors.white,
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 11),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(15),
        side: const BorderSide(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(15, 14, 15, 7),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    section.toUpperCase(),
                    style: const TextStyle(
                      color: AppColors.primary,
                      fontSize: 10,
                      letterSpacing: 0.8,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                Text(
                  '${articles.length} tópico(s)',
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 10,
                  ),
                ),
              ],
            ),
          ),
          ...List.generate(articles.length, (index) {
            final article = articles[index];

            return Column(
              children: [
                if (index > 0)
                  const Divider(height: 1, indent: 14, endIndent: 14),
                ExpansionTile(
                  tilePadding: const EdgeInsets.symmetric(horizontal: 15),
                  childrenPadding: const EdgeInsets.fromLTRB(15, 0, 15, 16),
                  iconColor: AppColors.primary,
                  collapsedIconColor: AppColors.textSecondary,
                  title: Text(
                    article.question,
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        article.answer,
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 12,
                          height: 1.55,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            );
          }),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(25),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: AppColors.border),
      ),
      child: const Column(
        children: [
          Icon(
            Icons.search_off_rounded,
            size: 37,
            color: AppColors.textSecondary,
          ),
          SizedBox(height: 10),
          Text(
            'Nenhum resultado encontrado',
            style: TextStyle(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.w800,
              fontSize: 13,
            ),
          ),
          SizedBox(height: 5),
          Text(
            'Tente pesquisar por outro termo.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.textSecondary, fontSize: 11),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final articles = _filteredArticles;

    final sections = articles
        .map((article) => article.section)
        .toSet()
        .toList();

    return Scaffold(
      backgroundColor: const Color(0xFFF6F7FA),
      appBar: AppBar(
        title: const Text(
          'Central de ajuda',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(15, 15, 15, 28),
        children: [
          _buildHeader(),
          const SizedBox(height: 15),
          _buildSearchField(),
          const SizedBox(height: 17),
          if (_query.trim().isEmpty)
            const Padding(
              padding: EdgeInsets.only(bottom: 11),
              child: Text(
                'EXPLORE OS ASSUNTOS',
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontWeight: FontWeight.w900,
                  fontSize: 10,
                  letterSpacing: 0.8,
                ),
              ),
            ),
          if (articles.isEmpty)
            _buildEmptyState()
          else
            ...sections.map((section) {
              final sectionArticles = articles
                  .where((article) => article.section == section)
                  .toList();

              return _buildSection(section, sectionArticles);
            }),
          const SizedBox(height: 5),
          const Center(
            child: Text(
              'NOTILE CASH • SUSTAIN SOLUTION TECHNOLOGY',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppColors.textSecondary,
                fontSize: 9,
                letterSpacing: 0.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
