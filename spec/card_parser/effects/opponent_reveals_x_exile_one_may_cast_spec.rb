# frozen_string_literal: true

require "spec_helper"

RSpec.describe "When ~ enters, target opponent reveals X cards from their hand, where X is the number of Goblins you control. You choose one of those cards. That player exiles it. If an instant or sorcery card is exiled this way, you may cast it for as long as you control ~, and mana of any type can be spent to cast that spell." do
  include_context "two player game"

  let(:text) do
    "Parsed Taster Test {2}{B}\nCreature — Goblin Warlock\n" \
      "When ~ enters, target opponent reveals X cards from their hand, where X is the number of Goblins you control. You choose one of those cards. That player exiles it. If an instant or sorcery card is exiled this way, you may cast it for as long as you control ~, and mana of any type can be spent to cast that spell.\n" \
      "2/2\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedGoblinPal)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse("Parsed Goblin Pal {R}\nCreature — Goblin\n1/1\n")))
    end
    unless Magic::Cards.const_defined?(:ParsedTasterTest)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
  end

  before { go_to_main_phase! }

  let!(:bolt) { Card("Lightning Bolt", owner: p2).tap { p2.hand.add(_1) } }
  let!(:bears) { Card("Grizzly Bears", owner: p2).tap { p2.hand.add(_1) } }
  let!(:shock) { Card("Shock", owner: p2).tap { p2.hand.add(_1) } }

  def enter_taster
    ResolvePermanent("Parsed Goblin Pal", owner: p1)
    p1.add_mana(black: 3)
    @taster = Card("Parsed Taster Test", owner: p1)
    p1.cast(card: @taster) { |a| a.pay_mana(generic: { black: 2 }, black: 1) }
    game.stack.resolve!
    game.settle!
    game.stack.resolve!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "has the opponent reveal one card per Goblin (the Taster counts itself), then exiles the one you choose" do
    enter_taster

    reveal = game.choices.first
    expect(reveal).to be_a(Magic::Choice::OpponentRevealsFromHand)
    expect(reveal.amount).to eq(2)
    game.resolve_choice!(cards: [bolt, bears])

    game.resolve_choice!(target: bolt)
    expect(game.exile.cards).to include(bolt)
    expect(p2.hand.cards).to include(bears, shock)
  end

  it "lets you cast an exiled instant, with any mana type, while you control the Taster" do
    enter_taster
    game.resolve_choice!(cards: [bolt, bears])
    game.resolve_choice!(target: bolt)

    expect(game.play_permissions.permits?(bolt, p1)).to be(true)
    expect(game.play_permissions.any_mana?(bolt, p1)).to be(true)
  end

  it "stops the permission when you no longer control the Taster" do
    enter_taster
    game.resolve_choice!(cards: [bolt, bears])
    game.resolve_choice!(target: bolt)
    p1.creatures.find { _1.name == "Parsed Taster Test" }.destroy!
    game.settle!

    expect(game.play_permissions.permits?(bolt, p1)).to be(false)
  end

  it "gives no permission for a creature card" do
    enter_taster
    game.resolve_choice!(cards: [bolt, bears])
    game.resolve_choice!(target: bears)

    expect(game.exile.cards).to include(bears)
    expect(game.play_permissions.permits?(bears, p1)).to be(false)
  end
end
