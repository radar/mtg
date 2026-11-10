# frozen_string_literal: true

require "spec_helper"

RSpec.describe "At the beginning of your end step, if you control a creature, look at the top seven cards of your library. Then you may sacrifice a creature. If you do, you may put a creature card with mana value X or less from among those cards onto the battlefield, where X is 1 plus the sacrificed creature's mana value. Put the rest on the bottom of your library in a random order." do
  include_context "two player game"

  let(:text) do
    <<~TEXT
      Parsed Ritual {1}{G}
      Enchantment
      At the beginning of your end step, if you control a creature, look at the top seven cards of your library. Then you may sacrifice a creature. If you do, you may put a creature card with mana value X or less from among those cards onto the battlefield, where X is 1 plus the sacrificed creature's mana value. Put the rest on the bottom of your library in a random order.
    TEXT
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedRitual)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    ResolvePermanent("Parsed Ritual", owner: p1)
  end

  let!(:cards) do
    names = ["Terror Of The Peaks", "Grizzly Bears", "Llanowar Elves", "Sol Ring", "Forest", "Island", "Swamp", "Plains"]
    names.map { Card(_1, owner: p1) }.tap { |list| list.reverse_each { p1.library.add(_1) } }
  end
  let(:terror) { cards[0] }
  let(:bears) { cards[1] }
  let(:elves) { cards[2] }

  def bottom(count) = p1.library.cards.last(count)

  def end_step!(player = p1)
    game.notify!(Magic::Events::BeginningOfEndStep.new(active_player: player))
    game.settle!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "does nothing without a creature" do
    end_step!

    expect(game.choices).to be_empty
  end

  it "does nothing on the opponent's end step" do
    ResolvePermanent("Grizzly Bears", owner: p1)
    end_step!(p2)

    expect(game.choices).to be_empty
  end

  context "when you control a creature" do
    let!(:fodder) { ResolvePermanent("Grizzly Bears", owner: p1) }

    it "puts all seven on the bottom and keeps your creature if you decline to sacrifice" do
      end_step!
      expect(game.choices.first.looked_at).to eq(cards.first(7))
      game.skip_choice!

      expect(fodder.zone).to eq(game.battlefield)
      expect(bottom(7)).to contain_exactly(*cards.first(7))
      expect(p1.library.cards.first).to eq(cards[7])
    end

    it "sacrifices, then puts a creature with mana value 1 plus the sacrificed creature's or less onto the battlefield" do
      end_step!
      game.resolve_choice!(target: fodder)
      choice = game.choices.first

      expect(p1.graveyard.cards.map(&:name)).to include("Grizzly Bears")
      expect(choice.choices).to contain_exactly(bears, elves)

      game.resolve_choice!(target: bears)
      game.settle!

      expect(p1.creatures.map(&:card)).to include(bears)
      expect(bottom(6)).to contain_exactly(terror, elves, *cards[3..6])
    end

    it "puts everything on the bottom when you decline to put a creature" do
      end_step!
      game.resolve_choice!(target: fodder)
      game.skip_choice!

      expect(bottom(7)).to contain_exactly(*cards.first(7))
      expect(p1.creatures.map(&:card)).not_to include(bears)
    end
  end
end
