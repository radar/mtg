# frozen_string_literal: true

require "spec_helper"

# The Creation of Avacyn's three chapters share the card they exile, so one spec covers
# SearchExileFaceDown, TurnExiledCardFaceUpLoseLife and MayPutExiledCreatureOntoBattlefieldOrHand.
RSpec.describe "Search your library for a card, exile it face down, then shuffle." do
  include_context "two player game"

  let(:text) do
    "Parsed Avacyn Saga {2}{B}{B}\nEnchantment — Saga\n" \
      "I — Search your library for a card, exile it face down, then shuffle.\n" \
      "II — Turn the exiled card face up. If it's a creature card, you lose life equal to its mana value.\n" \
      "III — You may put the exiled card onto the battlefield if it's a creature card. If you don't put it onto the " \
      "battlefield, put it into its owner's hand.\n"
  end

  let(:card) { Card("Parsed Avacyn Saga", owner: p1) }
  let!(:bears) { Card("Grizzly Bears", owner: p1).tap { p1.library.add(_1) } }
  let!(:forest) { Card("Forest", owner: p1).tap { p1.library.add(_1) } }

  def next_chapter
    2.times { game.next_turn }
    go_to_main_phase!
    game.stack.resolve!
    game.tick!
    game.settle!
  end

  def exile_a(chosen) = game.resolve_choice!(targets: [chosen])

  before do
    unless Magic::Cards.const_defined?(:ParsedAvacynSaga)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    p1.hand.add(card)
    go_to_main_phase!
    p1.add_mana(black: 4)
    p1.cast(card: card) { _1.pay_mana(black: 2, generic: { black: 2 }) }
    game.stack.resolve!
    game.tick!
    game.settle!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "I exiles a card of your choice from your library" do
    exile_a(bears)

    expect(game.exile.cards).to include(bears)
    expect(p1.library.cards).not_to include(bears)
  end

  context "when a creature card was exiled" do
    before { exile_a(bears) }

    it "II makes you lose life equal to its mana value" do
      expect { next_chapter }.to change { p1.life }.by(-bears.mana_value)
    end

    it "III puts it onto the battlefield when you agree" do
      next_chapter
      next_chapter
      game.resolve_choice!

      expect(p1.creatures.map(&:name)).to include("Grizzly Bears")
    end

    it "III puts it into your hand when you decline" do
      next_chapter
      next_chapter
      game.skip_choice!

      expect(p1.hand.cards).to include(bears)
    end
  end

  context "when a noncreature card was exiled" do
    before { exile_a(forest) }

    it "II loses no life" do
      expect { next_chapter }.not_to(change { p1.life })
    end

    it "III puts it into your hand" do
      next_chapter
      next_chapter

      expect(p1.hand.cards).to include(forest)
    end
  end
end
