# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Once each turn, you may cast a spell with mana value less than or equal to the number of Elves and Faeries you control from among cards exiled with ~ this turn without paying its mana cost." do
  include_context "two player game"

  let(:text) do
    "Parsed Fae Keeper {1}{G}\nCreature — Elf Faerie\n" \
      "Once each turn, you may cast a spell with mana value less than or equal to the number of Elves and Faeries you control from among cards exiled with ~ this turn without paying its mana cost.\n" \
      "2/2\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedFaeKeeper)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
  end

  before { go_to_main_phase! }

  let!(:keeper) { ResolvePermanent("Parsed Fae Keeper", owner: p1) }
  let(:bears) { Card("Llanowar Elves", owner: p2) } # mana value 1
  let(:shock) { Card("Shock", owner: p2) }
  let(:angel) { Card("Serra Angel", owner: p2) } # mana value 5

  def exile_with_keeper(*cards)
    cards.each do |card|
      p2.library.add(card)
      keeper.exile_with_this!(card)
    end
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "lets you cast a cheap exiled card for free" do
    exile_with_keeper(bears)
    p1.cast(card: bears)
    game.stack.resolve!

    expect(p1.creatures.map(&:name)).to include("Llanowar Elves")
  end

  it "allows only one such cast each turn" do
    exile_with_keeper(bears, shock)
    p1.cast(card: shock) { _1.targeting(p2) }
    game.stack.resolve!

    expect { p1.cast(card: bears) }.to raise_error(Magic::IllegalAction)
  end

  it "does not allow a spell with mana value above the number of Elves and Faeries you control" do
    exile_with_keeper(angel)

    expect { p1.cast(card: angel) }.to raise_error(Magic::IllegalAction)
  end

  it "does not allow a card exiled on an earlier turn" do
    exile_with_keeper(bears)
    current_turn.end!
    current_turn.cleanup!
    go_to_main_phase_for!(p2)
    go_to_main_phase_for!(p1)

    expect { p1.cast(card: bears) }.to raise_error(Magic::IllegalAction)
  end
end
