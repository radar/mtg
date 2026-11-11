# frozen_string_literal: true

require "spec_helper"

RSpec.describe "~ deals X damage to target creature. When that creature dies this turn, exile a number of cards from the top of your library equal to its power, then choose a card exiled this way. Until the end of your next turn, you may play that card." do
  include_context "two player game"

  let(:text) do
    "Parsed Blaze Test {X}{R}\nInstant\n" \
      "~ deals X damage to target creature. When that creature dies this turn, exile a number of cards from the top of your library equal to its power, then choose a card exiled this way. Until the end of your next turn, you may play that card.\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedBlazeTest)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
  end

  before { go_to_main_phase! }

  let(:spell) { Card("Parsed Blaze Test", owner: p1) }
  let!(:bears) { ResolvePermanent("Grizzly Bears", owner: p2) }

  def cast_blaze(x)
    p1.add_mana(red: x + 1)
    p1.cast(card: spell, value_for_x: x) do |action|
      action.pay_mana(x: { red: x }, red: 1)
      action.targeting(bears)
    end
    game.stack.resolve!
    game.settle!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "exiles cards equal to the dead creature's power and lets you pick one to play" do
    top = p1.library.first(3).to_a
    cast_blaze(2)

    expect(p2.graveyard.cards.map(&:name)).to include("Grizzly Bears")
    expect(game.exile.cards).to include(*top.first(2))
    expect(game.exile.cards).not_to include(top[2])

    game.resolve_choice!(target: top.first)
    expect(game.play_permissions.permits?(top.first, p1)).to be(true)
    expect(game.play_permissions.permits?(top[1], p1)).to be(false)
  end

  it "does nothing when the creature survives" do
    top = p1.library.first(2).to_a
    cast_blaze(1)

    expect(p2.creatures.map(&:name)).to include("Grizzly Bears")
    expect(game.exile.cards).not_to include(*top)
    expect(game.choices).to be_empty
  end
end
