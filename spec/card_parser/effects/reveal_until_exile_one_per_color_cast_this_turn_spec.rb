# frozen_string_literal: true

require "spec_helper"

RSpec.describe "At the beginning of your first main phase, reveal cards from the top of your library until you reveal X nonland cards, where X is the number of colors among permanents you control. For each of those colors, you may exile a card of that color from among the revealed cards. Then shuffle. You may cast the exiled cards this turn." do
  include_context "two player game"
  let(:on_the_draw) { true }

  let(:text) do
    "Parsed Prism Scholar {2}{U}{R}\nCreature — Human Wizard\n" \
      "At the beginning of your first main phase, reveal cards from the top of your library until you reveal X nonland cards, where X is the number of colors among permanents you control. For each of those colors, you may exile a card of that color from among the revealed cards. Then shuffle. You may cast the exiled cards this turn.\n" \
      "2/2\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedPrismScholar)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
  end

  let(:filler) { Card("Forest", owner: p1) }
  let(:forest) { Card("Forest", owner: p1) }
  let(:bears) { Card("Grizzly Bears", owner: p1) }
  let(:shock) { Card("Shock", owner: p1) }
  let(:trooper) { Card("Alaborn Trooper", owner: p1) }
  let(:choice) { game.choices.last }

  before do
    # Blue and red from the Scholar, white from the Trooper: 3 colors among permanents.
    ResolvePermanent("Parsed Prism Scholar", owner: p1)
    ResolvePermanent("Alaborn Trooper", owner: p1)
    # Top of library: filler (drawn in the draw step), Forest, Grizzly Bears, Shock, Alaborn Trooper
    [trooper, shock, bears, forest, filler].each { |card| p1.library.add(card) }
    go_to_main_phase!
    game.settle!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "reveals cards until X nonland cards, X being the colors among your permanents" do
    expect(choice.class.name).to end_with("::ExileOnePerColorFromRevealed")
    expect(choice.colors).to contain_exactly(:white, :blue, :red)
    expect(choice.revealed).to eq([forest, bears, shock, trooper])
  end

  it "exiles a card of each chosen color and lets you cast them this turn" do
    game.resolve_choice!(exiles: { red: shock, white: trooper })

    expect([shock, trooper].map(&:zone)).to all(be_exile)
    expect(bears.zone).to eq(p1.library)
    expect(game.play_permissions.permits?(shock, p1)).to be(true)
    expect(game.play_permissions.permits?(trooper, p1)).to be(true)
    expect(game.play_permissions.permits?(bears, p1)).to be(false)
  end

  it "may exile nothing" do
    game.resolve_choice!(exiles: {})

    expect([forest, bears, shock, trooper].map(&:zone)).to all(eq(p1.library))
  end

  it "rejects a card that is not of the named color" do
    expect { game.resolve_choice!(exiles: { red: bears }) }.to raise_error(ArgumentError)
  end
end
