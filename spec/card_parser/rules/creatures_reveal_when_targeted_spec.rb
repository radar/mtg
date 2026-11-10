# frozen_string_literal: true

require "spec_helper"

RSpec.describe %(Creatures you control have "Whenever ~ becomes the target of a spell or ability, reveal the top card of your library. If it's a land card, put it onto the battlefield. Otherwise, put it into your hand. This ability triggers only twice each turn.") do
  include_context "two player game"

  let(:text) do
    "Parsed Winged Sage {1}{G}{U}\nCreature — Bird Wizard\nFlying\n" \
      "Creatures you control have \"Whenever ~ becomes the target of a spell or ability, reveal the top card of your library. If it's a land card, put it onto the battlefield. Otherwise, put it into your hand. This ability triggers only twice each turn.\"\n" \
      "3/4\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedWingedSage)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  let!(:seer) { ResolvePermanent("Parsed Winged Sage", owner: p1) }

  def target_with_growth(creature, player: p1)
    player.add_mana(green: 2)
    player.cast(card: Card("Titanic Growth", owner: player)) do
      _1.auto_pay_mana
      _1.targeting(creature)
    end
    game.settle!
  end

  def resolve_all
    game.stack.resolve! until game.stack.empty?
    game.settle!
  end

  def put_on_top(name)
    Card(name, owner: p1).tap { p1.library.add(_1) }
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "also parses the non-granting Alchemy wording" do
    line = "Whenever a creature you control becomes the target of a spell or ability, reveal the top card of your library. If it's a land card, put it onto the battlefield. Otherwise, put it into your hand. This ability triggers only twice each turn."

    expect(Magic::CardParser::Rules::CreaturesRevealWhenTargeted.parse(line)).not_to be_nil
  end

  it "puts a revealed land onto the battlefield" do
    forest = put_on_top("Forest")
    target_with_growth(seer)
    resolve_all

    expect(p1.permanents.map(&:card)).to include(forest)
  end

  it "puts a revealed nonland card into your hand" do
    bears = put_on_top("Grizzly Bears")
    target_with_growth(seer)
    resolve_all

    expect(p1.hand.cards).to include(bears)
  end

  it "gives other creatures you control the ability" do
    other = ResolvePermanent("Serra Angel", owner: p1)
    bears = put_on_top("Grizzly Bears")
    target_with_growth(other)
    resolve_all

    expect(p1.hand.cards).to include(bears)
  end

  it "ignores a creature an opponent controls" do
    theirs = ResolvePermanent("Serra Angel", owner: p2)
    bears = put_on_top("Grizzly Bears")
    target_with_growth(theirs, player: p2)
    resolve_all

    expect(p1.hand.cards).not_to include(bears)
  end

  it "triggers only twice each turn for a creature" do
    3.times { put_on_top("Grizzly Bears") }
    hand_before = p1.hand.cards.count
    3.times { target_with_growth(seer) }
    resolve_all

    expect(p1.hand.cards.count - hand_before).to eq(2)
  end
end
