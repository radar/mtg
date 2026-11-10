# frozen_string_literal: true

require "spec_helper"

RSpec.describe Magic::CardParser::Effects::OpponentExilesTopThreeYouMayPlay do
  include_context "two player game"

  let(:text) do
    "Parsed Insight {5}{B}\nSorcery\n" \
      "Target opponent exiles the top three cards of their library. Until the end of your next turn, you may play " \
      "those cards. If you cast a spell this way, mana of any type can be spent to cast it.\n"
  end

  let(:spell) { Card("Parsed Insight", owner: p1).tap { p1.hand.add(_1) } }

  before do
    unless Magic::Cards.const_defined?(:ParsedInsight)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  def cast!
    p1.add_mana(black: 6)
    p1.cast(card: spell) do |a|
      a.pay_mana(generic: { black: 5 }, black: 1)
      a.targeting(p2)
    end
    game.stack.resolve!
    game.settle!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "exiles the top three cards of the opponent's library" do
    top = p2.library.cards.first(3)
    cast!

    expect(top.map(&:zone)).to all(be_exile)
    expect(p2.library.cards.size).to eq(4)
  end

  it "lets you play those cards until the end of your next turn, but not your opponent" do
    top = p2.library.cards.first(3)
    cast!

    expect(top.map { game.play_permissions.permits?(_1, p1) }).to all(be(true))
    expect(game.play_permissions.permits?(top.first, p2)).to be(false)

    2.times { game.next_turn }
    expect(game.play_permissions.permits?(top.first, p1)).to be(true)
    game.next_turn
    expect(game.play_permissions.permits?(top.first, p1)).to be(false)
  end

  it "lets mana of any type pay for a spell cast this way" do
    bears = Card("Grizzly Bears", owner: p2)
    p2.library.add(bears)
    cast!
    p1.add_mana(blue: 2)
    p1.cast(card: bears) { |a| a.pay_mana(generic: { blue: 1 }, blue: 1) }
    game.stack.resolve!
    game.settle!

    expect(p1.creatures.map(&:name)).to include("Grizzly Bears")
  end
end
